defmodule ClinicDemo.Planning.WhatIf do
  @moduledoc """
  A what-if over the visits still ahead of the clinic: what an intervention would do to
  the revenue those visits recognize, as a paired difference against doing nothing new.

  Each visit's completion rate is what history teaches (`ClinicDemo.Finance.Forecast`).
  An intervention changes that rate, `ClinicDemo.Planning.VisitRevenue` turns the rate and
  one random draw into revenue, and the same draws are read under both interventions for
  each `{visit, replication}` (common random numbers). `AshPlanning.Compare` pairs the two
  by that key and reports the mean difference with an interval.

  Everything here is a simulation. The result is `AshPlanning.Compare`'s, and it carries
  the `"SIMULATION"` label; nothing is written to the ledger or the books. A visit with no
  terminal history anywhere has no rate to simulate: its runs are dropped on both sides
  with reason `:no_history`, and the result lists them rather than counting them as zero.

  The interventions are assumptions, not findings: `:reminders` cuts the share of visits
  that lapse by 30 percent. The figure is a parameter of the demo, not
  something the clinic's history measured.
  """

  alias AshDiscreteBusinessEvents.Simulation.Outcome
  alias AshPlanning.Compare
  alias ClinicDemo.Finance
  alias ClinicDemo.Finance.Forecast
  alias ClinicDemo.Planning.VisitRevenue

  @reminder_lapse_cut 0.3
  @default_replications 20
  @default_weeks 4

  @type intervention :: :as_is | :reminders

  @doc "The interventions a what-if can compare."
  @spec interventions() :: [intervention()]
  def interventions, do: [:as_is, :reminders]

  @doc """
  Compares `:alt` against `:base` (defaults `:reminders` against `:as_is`) over the
  scheduled visits of the next `:weeks` (default #{@default_weeks}), each simulated at
  `:replications` (default #{@default_replications}) replications. `:as_of` pins "now".

  `{:error, :no_pairs}` when no visit has history to simulate from.
  """
  @spec compare(keyword()) ::
          {:ok, Compare.Result.t()} | {:error, :no_pairs | {:unknown_intervention, term()}}
  def compare(opts \\ []) do
    base = Keyword.get(opts, :base, :as_is)
    alt = Keyword.get(opts, :alt, :reminders)
    replications = Keyword.get(opts, :replications, @default_replications)
    weeks = Keyword.get(opts, :weeks, @default_weeks)

    with :ok <- known(base),
         :ok <- known(alt) do
      visits = Finance.scheduled_with_prices(weeks, Keyword.take(opts, [:as_of]))
      rates = Finance.historical_outcomes() |> Forecast.build_rates()

      rated =
        Enum.map(visits, fn visit ->
          {visit,
           Forecast.completion_rate(
             rates,
             visit.appointment_type_id,
             visit.clinician_id,
             weekday(visit)
           )}
        end)

      paired(rated, base, alt, replications)
    end
  end

  @doc """
  The pure half: `rated` is `[{visit, {rate, tier, observations}}]` (a visit as
  `Finance.scheduled_with_prices/2` emits it, its rate as `Forecast.completion_rate/4`
  answers). Same result as `compare/1`, with no reads.
  """
  @spec paired(
          [{map(), {Decimal.t(), Forecast.tier(), non_neg_integer()}}],
          intervention(),
          intervention(),
          pos_integer()
        ) ::
          {:ok, Compare.Result.t()} | {:error, :no_pairs}
  def paired(rated, base, alt, replications) do
    with {:ok, base_snapshot} <- snapshot(base, rated, replications),
         {:ok, alt_snapshot} <- snapshot(alt, rated, replications) do
      Compare.paired(base_snapshot, alt_snapshot)
    end
  end

  defp snapshot(intervention, rated, replications) do
    runs =
      for {visit, rate} <- rated, replication <- 0..(replications - 1)//1 do
        {{visit.id, replication}, run(intervention, visit, rate, replication)}
      end

    Compare.snapshot(Atom.to_string(intervention), runs)
  end

  defp run(_intervention, _visit, {_rate, _tier, 0}, _replication), do: {:error, :no_history}

  defp run(intervention, visit, {rate, _tier, _observations}, replication) do
    features = %{
      completion_rate: apply_intervention(intervention, Decimal.to_float(rate)),
      amount: Decimal.to_float(visit.amount)
    }

    {:ok,
     Outcome.simulate(VisitRevenue, features, subject: visit.id, replication_id: replication)}
  end

  defp apply_intervention(:as_is, rate), do: rate
  defp apply_intervention(:reminders, rate), do: rate + @reminder_lapse_cut * (1.0 - rate)

  defp known(intervention) when intervention in [:as_is, :reminders], do: :ok
  defp known(other), do: {:error, {:unknown_intervention, other}}

  defp weekday(visit), do: Date.day_of_week(DateTime.to_date(visit.scheduled_at))
end
