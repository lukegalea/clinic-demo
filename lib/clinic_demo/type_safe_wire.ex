defmodule ClinicDemo.TypeSafeWire do
  @moduledoc """
  The `req_llm:` seam both System One spikes evaluate through, so an
  Ollaya model id reaches ReqLLM in the form `ReqLLM.evaluate/4` accepts.

  The spikes describe a TypeSafe model as a tuple,
  `{:typesafe, model_id, transport_opts}`
  (`ClinicDemo.SystemOneSpike.Models`, `ClinicDemo.EvidenceSpike.Models`).
  Since req_llm 1.29, `evaluate` resolves a tuple only against its catalog,
  and an in-zone Ollaya model is in no catalog. It takes such a model as a
  **full inline spec** with evaluation capability and execution metadata
  instead, and the transport (`base_url`, `api_key`, `receive_timeout`,
  `req_http_options`) cannot ride that spec: it goes as call options.

  `evaluate/4` does that split and nothing else: `inline_spec/1` for the
  model, and the tuple's options merged under the call's own. The request
  ReqLLM's TypeSafe provider builds, the endpoint it reaches and the reply
  it decodes are unchanged. Any other model spec passes through untouched.
  """

  # The TypeSafe wire contract (POST /v1/systemone), as req_llm checks it
  # for the `:typesafe` provider before it will send an evaluation.
  @wire %{
    family: "typesafe_systemone",
    wire_protocol: "typesafe_systemone",
    path: "/v1/systemone"
  }

  @doc "Same contract as `ReqLLM.evaluate/4`."
  def evaluate({:typesafe, model_id, tuple_opts}, state, questions, opts)
      when is_binary(model_id) and is_list(tuple_opts) do
    ReqLLM.evaluate(inline_spec(model_id), state, questions, Keyword.merge(tuple_opts, opts))
  end

  def evaluate(model, state, questions, opts),
    do: ReqLLM.evaluate(model, state, questions, opts)

  @doc """
  The inline model spec req_llm evaluates an uncatalogued TypeSafe model by.
  It carries the model id and the wire contract only, never an endpoint.
  """
  def inline_spec(model_id) when is_binary(model_id) do
    %{
      provider: :typesafe,
      id: model_id,
      model: model_id,
      provider_model_id: model_id,
      capabilities: %{evaluate: true},
      execution: %{
        evaluate: Map.merge(%{supported: true, provider_model_id: model_id}, @wire)
      }
    }
  end
end
