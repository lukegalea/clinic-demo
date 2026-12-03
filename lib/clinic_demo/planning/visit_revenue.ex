defmodule ClinicDemo.Planning.VisitRevenue do
  @moduledoc """
  The clinic's outcome model for one scheduled visit: the revenue it recognizes,
  `amount` when the visit completes and zero when it lapses.

  `AshDiscreteBusinessEvents.Simulation.Outcome` supplies one draw per declared stream,
  keyed by the visit and the replication only. The intervention reaches the model as
  `features` (the completion rate it leaves the visit with), never as the seed, so two
  interventions read the same draw for the same visit and replication. That is what
  makes `ClinicDemo.Planning.WhatIf`'s paired difference a difference between the
  interventions and not between the dice.

  Pure: no clock, no storage, no draws of its own.
  """

  @behaviour AshDiscreteBusinessEvents.Simulation.Outcome

  @impl true
  def streams, do: ["completion"]

  @impl true
  def outcome(%{completion_rate: rate, amount: amount}, %{"completion" => draw}),
    do: if(draw < rate, do: amount, else: 0.0)
end
