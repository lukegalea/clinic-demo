defmodule ClinicDemo.Planning.WhatIfTest do
  @moduledoc """
  The what-if is a paired simulation: the same draw per visit and replication under
  both interventions, a SIMULATION label on the result, and every run the pairing
  leaves out listed.
  """

  use ExUnit.Case, async: true

  alias ClinicDemo.Planning.{VisitRevenue, WhatIf}

  defp visit(n), do: %{id: "00000000-0000-0000-0000-0000000001#{n}0", amount: Decimal.new("100")}
  defp rated(n, rate), do: {visit(n), {Decimal.from_float(rate), :global, 12}}

  describe "paired/4" do
    test "reminders never do worse than as-is on the same draws, and the result is labelled" do
      rows = for n <- 1..5, do: rated(n, 0.5)

      assert {:ok, result} = WhatIf.paired(rows, :as_is, :reminders, 20)

      assert result.label == "SIMULATION"
      assert result.pairs == 100
      assert result.dropped == []
      # Common random numbers: a higher completion rate on the same draw can only
      # turn a lapse into a completion, so every pair differs by 0 or by the price.
      assert result.mean_difference > 0
      assert result.interval.low > 0
      assert AshPlanning.Compare.encode(result)["operational"] == false
    end

    test "a scenario against itself differs by exactly zero" do
      rows = for n <- 1..3, do: rated(n, 0.4)

      assert {:ok, result} = WhatIf.paired(rows, :as_is, :as_is, 10)
      assert result.mean_difference == 0.0
    end

    test "a visit with no history anywhere is dropped on both sides, not counted as zero" do
      silent = {visit(9), {Decimal.new(0), :global, 0}}

      assert {:ok, result} = WhatIf.paired([rated(1, 0.5), silent], :as_is, :reminders, 4)

      assert result.pairs == 4
      dropped = result.dropped
      assert length(dropped) == 8
      assert Enum.all?(dropped, &(&1.reason == {:errored, :no_history}))
      assert dropped |> Enum.map(& &1.key) |> Enum.uniq() |> length() == 4
      assert dropped |> Enum.map(&elem(&1.key, 0)) |> Enum.uniq() == [visit(9).id]
    end

    test "nothing to simulate from is an error, never an empty result" do
      silent = {visit(9), {Decimal.new(0), :global, 0}}

      assert {:error, :no_pairs} = WhatIf.paired([silent], :as_is, :reminders, 4)
      assert {:error, :no_pairs} = WhatIf.paired([], :as_is, :reminders, 4)
    end
  end

  describe "compare/1" do
    test "an intervention the clinic does not model is refused before any read" do
      assert {:error, {:unknown_intervention, :bribes}} = WhatIf.compare(alt: :bribes)
      assert {:error, {:unknown_intervention, "x"}} = WhatIf.compare(base: "x")
    end
  end

  describe "VisitRevenue" do
    test "pays the amount below the completion rate and nothing at or above it" do
      features = %{completion_rate: 0.5, amount: 80.0}

      assert VisitRevenue.outcome(features, %{"completion" => 0.49}) == 80.0
      assert VisitRevenue.outcome(features, %{"completion" => 0.5}) == 0.0
      assert VisitRevenue.streams() == ["completion"]
    end
  end
end
