defmodule ClinicDemo.Planning.Models.MobileVisits do
  @moduledoc """
  The clinic's mobile-visits model: which reviewed artifacts it is, and where they live.

  It plans **one veterinarian's one day**: a bounded set of mobile visits, each with
  an explicit window, between the clinic (where the day starts and ends) and clients'
  addresses, around the veterinarian's pinned in-clinic work and blocked time, with
  every leg of travel an explicit interval priced from the pinned
  `ClinicDemo.Scheduling.TravelMatrix`. A pair the matrix marks unreachable is
  refused, never cheap. There is no parameter decision: the model's parameters are
  its inputs (windows, commitments, matrix).

  Like `ClinicDemo.Planning.Models.WeeklyRoster`, one `model :mobile_visits` declaration
  states the artifacts, which are content-hashed at compile time: editing the model, the
  checker or the validator is a new version that must be published and bound before a plan
  can use it. The rest of `AshPlanning.Model` is `ClinicDemo.Planning.MobilePlan`.
  """

  use AshPlanning.Model, otp_app: :clinic_demo

  alias ClinicDemo.Planning.MobilePlan

  model :mobile_visits do
    purpose(:"planning.mobile_visits")
    model_file("priv/planning/mobile_visits.mzn")
    checker_file("priv/planning/mobile_visits.mzc.mzn")
    validator(ClinicDemo.Planning.MobileValidator)
    validator_file("lib/clinic_demo/planning/mobile_validator.ex")

    # GAP: Solverl does not declare `:routing` although this model uses `circuit` under
    # Gecode, so the compile-time capability check (`backend`) cannot be asked here
    # (https://github.com/lukegalea/ash_planning/issues/11).
    capabilities([:integer_variables, :routing, :time_windows, :no_overlap])

    # What a solve may use: Solverl's own wall-clock limits plus the memory ceiling
    # `prlimit` enforces. Structural values only; no input data.
    backend_profile(%{
      "solver" => "gecode",
      "time_limit_ms" => 60_000,
      "solution_timeout_ms" => 30_000,
      "memory_bytes" => 1_000_000_000
    })
  end

  @impl true
  defdelegate scope(opts), to: MobilePlan

  @impl true
  defdelegate build(run, opts, cutoff, definitions), to: MobilePlan

  @impl true
  defdelegate decode(payload, answer), to: MobilePlan

  @impl true
  defdelegate summarize(assignments, payload, candidate), to: MobilePlan

  @impl true
  defdelegate obligations(assignments), to: MobilePlan

  @impl true
  defdelegate validate(payload, assignments), to: MobilePlan

  @impl true
  defdelegate current_inputs(payload, context), to: MobilePlan

  @impl true
  defdelegate apply_plan(candidate, payload, context), to: MobilePlan
end
