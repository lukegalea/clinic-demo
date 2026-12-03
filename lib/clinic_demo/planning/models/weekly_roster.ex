defmodule ClinicDemo.Planning.Models.WeeklyRoster do
  @moduledoc """
  The clinic's weekly staffing model: which reviewed artifacts it is, and where they
  live.

    * the model, `priv/planning/weekly_roster.mzn` (synthetic and public);
    * its solution checker, `priv/planning/weekly_roster.mzc.mzn`;
    * the independent validator, `ClinicDemo.Planning.RosterValidator`;
    * the parameter decision, `staffing.policy`;
    * the limits a solve runs under.

  One `model :weekly_roster` declaration (`AshPlanning.Model.Dsl`) states all of it. The
  three file artifacts are content-hashed at compile time, so a `ModelVersion` row's
  hashes are those of the code that is running, and editing the model, the checker or
  the validator is a new version that must be published and bound before a plan can use
  it. There is no compiler from the declaration to MiniZinc: the model is a document,
  and the hashes are how a plan says which one it was made with.

  The rest of `AshPlanning.Model` is the roster's plan, in `ClinicDemo.Planning.RosterPlan`.
  """

  use AshPlanning.Model, otp_app: :clinic_demo

  alias ClinicDemo.Planning.RosterPlan

  model :weekly_roster do
    purpose(:"planning.weekly_roster")
    model_file("priv/planning/weekly_roster.mzn")
    checker_file("priv/planning/weekly_roster.mzc.mzn")
    validator(ClinicDemo.Planning.RosterValidator)
    validator_file("lib/clinic_demo/planning/roster_validator.ex")
    decision("staffing.policy")
    capabilities([:integer_variables, :no_overlap, :time_windows])
    backend(AshPlanning.Backend.Solverl)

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
  defdelegate scope(opts), to: RosterPlan

  @impl true
  defdelegate build(run, opts, cutoff, definitions), to: RosterPlan

  @impl true
  defdelegate decode(payload, answer), to: RosterPlan

  @impl true
  defdelegate summarize(assignments, payload, candidate), to: RosterPlan

  @impl true
  defdelegate obligations(assignments), to: RosterPlan

  @impl true
  defdelegate validate(payload, assignments), to: RosterPlan

  @impl true
  defdelegate current_inputs(payload, context), to: RosterPlan

  @impl true
  defdelegate apply_plan(candidate, payload, context), to: RosterPlan
end
