defmodule ClinicDemo.Planning.Model do
  @moduledoc """
  The planning models the clinic runs, and the one loop they share.

  `ClinicDemo.Planning` runs several models (the weekly staffing roster, the mobile
  visits route) through **one** loop, which is `AshPlanning.Loop`: install and bind
  (`ClinicDemo.Planning.Install`), prepare a snapshot, solve and check
  (`ClinicDemo.Planning.Loop`), sign off (`FourEyes`), apply
  (`AshPlanning.Changes.ApplyCandidate`, behind the package's one fence). Each model is
  an `AshPlanning.Model`: its declaration and the callbacks that are its own. This
  module is only the list of them.
  """

  @models [ClinicDemo.Planning.Models.WeeklyRoster, ClinicDemo.Planning.Models.MobileVisits]

  @doc "Every model the clinic runs."
  @spec all() :: [module()]
  def all, do: @models

  @doc ~S[The model declared under `key` (`"weekly_roster"`, `"mobile_visits"`).]
  @spec for_key(String.t()) :: {:ok, module()} | :error
  def for_key(key), do: AshPlanning.Model.for_key(@models, key)

  @doc "Like `for_key/1`, raising for a key no model declares."
  @spec for_key!(String.t()) :: module()
  def for_key!(key) do
    case for_key(key) do
      {:ok, model} -> model
      :error -> raise ArgumentError, "no planning model is declared as #{inspect(key)}"
    end
  end
end
