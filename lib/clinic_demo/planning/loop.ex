defmodule ClinicDemo.Planning.Loop do
  @moduledoc """
  The clinic's side of the planning loop: `AshPlanning.Loop` told which resources are
  the clinic's, who the planner is, and which models it runs. The loop itself (prepare,
  solve, check, the fence, the settlement of a refused apply) is the package's, and is
  the same for the weekly roster and the mobile visits.

    * `prepare/2` reads the run's model's inputs as of its knowledge cutoff, pins the
      binding valid at that cutoff and seals the snapshot (`ClinicDemo.Planning.Run`
      says who may write the run's axes: the planner, never a person).
    * `solve/2` solves a `:prepared` run and checks every candidate it returns.
    * `payload/1` is the run's decoded problem payload.

  The clinic stores `problem_payload` as written, so there is no `:unseal`. Applying is
  `AshPlanning.Changes.ApplyCandidate` on `ClinicDemo.Planning.Candidate`.
  """

  alias ClinicDemo.Planning.{Machinery, Model, ModelVersion, Run}

  @doc """
  Prepares a pending run. The options are the run's model's (`:week_start` for the
  roster, a Monday; `:day`, `:clinician_id` and `:matrix_key` for mobile visits) plus
  `:cutoff` (the knowledge cutoff, default now) and `:completeness` (the run's declared
  scope). A run that is not `:pending` is returned unchanged.
  """
  @spec prepare(struct(), keyword()) :: {:ok, struct()} | {:error, term()}
  def prepare(%Run{} = run, opts \\ []) do
    with {:ok, model, version} <- model_of(run) do
      AshPlanning.Loop.prepare(
        run,
        model,
        Keyword.merge(opts,
          actor: Machinery.actor(),
          model_version: version,
          binding: &binding(run, &1)
        )
      )
    end
  end

  @doc """
  Solves a prepared run and checks its candidates. Options: `:backend` (default
  `AshPlanning.Backend.Solverl`), `:backend_data`, `:checker_data` and `:await_timeout`,
  as `AshPlanning.Loop.solve/4`.
  """
  @spec solve(struct(), keyword()) :: {:ok, struct()} | {:error, term()}
  def solve(%Run{} = run, opts \\ []) do
    with {:ok, model, version} <- model_of(run) do
      AshPlanning.Loop.solve(
        run,
        model,
        version,
        Keyword.merge(opts,
          actor: Machinery.actor(),
          candidate: ClinicDemo.Planning.Candidate,
          check_result: ClinicDemo.Planning.CheckResult
        )
      )
    end
  end

  @doc "The run's decoded problem payload."
  @spec payload(struct()) :: {:ok, map()} | {:error, term()}
  def payload(%Run{} = run), do: AshPlanning.Loop.payload(run, :problem_payload)

  @doc "The planning model a run is for (the one its pinned model version is a version of), and that version."
  @spec model_of(struct()) :: {:ok, module(), struct()} | {:error, :model_version_unavailable}
  def model_of(%Run{model_version_id: id}) do
    with {:ok, version} <- Ash.get(ModelVersion, id, authorize?: false),
         {:ok, model} <- Model.for_key(version.key) do
      {:ok, model, version}
    else
      _ -> {:error, :model_version_unavailable}
    end
  end

  defp binding(run, cutoff), do: Run.resolve_binding(%{run | knowledge_cutoff: cutoff})
end
