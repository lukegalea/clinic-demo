# The Elixir half of scripts/fhir-facade-demo.sh: the FHIR-named façade's demo steps,
# walked through the code interfaces as a member of staff would. Run by the shell script
# (`mix run`), never on its own: it reads the instance's database from DB_NAME and PGPORT.
#
#   Step 1. Encounters as of last week; finish one through the façade; the appointment's
#           single audit row for that write, none under the façade, and the step its visit
#           process is at.
#   Step 2. Setting an encounter's status to `arrived` is refused with the façade's
#           `because:`, naming the attribute and the value, and the appointment is unchanged.
#
# Every check raises with what it expected and what it saw, so a broken step stops the run.

defmodule FhirFacadeDemo do
  @moduledoc false

  require Ash.Query

  alias ClinicDemo.Events.Event
  alias ClinicDemo.Fhir
  alias ClinicDemo.Scheduling
  alias ClinicDemo.Visits

  # A member of staff, as the clinic's own seeds and tests act.
  @staff %{id: "00000000-0000-0000-0000-0000000000ee", role: :veterinarian}

  def run do
    # The dev environment logs every query; the steps' own lines are the output.
    Logger.configure(level: :info)
    unique = System.unique_integer([:positive])
    last_week = DateTime.utc_now() |> DateTime.add(-7 * 24 * 3600, :second)
    booked_at = DateTime.add(last_week, -24 * 3600, :second) |> DateTime.truncate(:second)

    nurse = hire!(:nurse, "Demo Nurse #{unique}")
    vet = hire!(:veterinarian, "Dr. Demo #{unique}")
    patient = patient!(unique)
    appointment = book!(vet, patient, booked_at)
    pass("seed: a visit booked eight days ago (#{appointment.id})")

    step_1(appointment, nurse, last_week)
    step_2(vet, patient)
  end

  defp step_1(appointment, nurse, last_week) do
    # Last week the visit was booked and not yet seen: planned, read through the façade.
    then = Fhir.list_encounters!(actor: @staff, as_of: last_week)
    row = Enum.find(then, &(&1.id == appointment.id))

    expect!(
      row != nil,
      "the visit is an encounter as of last week",
      appointment.id,
      Enum.map(then, & &1.id)
    )

    expect!(row.status == :planned, "as of last week it was planned", :planned, row.status)

    pass(
      "step 1: as of #{DateTime.to_iso8601(last_week)}, #{length(then)} encounter(s); this one :planned"
    )

    # It arrives the way every visit does: the front desk completes the process's check-in.
    check_in!(appointment, nurse)
    [now] = Enum.filter(Fhir.list_encounters!(actor: @staff), &(&1.id == appointment.id))

    expect!(
      now.status == :arrived,
      "checked in through the process, it has arrived",
      :arrived,
      now.status
    )

    before = events(appointment.id)
    note = "Seen, examined and sent home well."
    finished = Fhir.finish_encounter!(appointment.id, note, actor: @staff)

    expect!(
      finished.status == :finished,
      "the façade's finish returns it finished",
      :finished,
      finished.status
    )

    source = Scheduling.get_appointment!(appointment.id, actor: @staff)
    expect!(source.status == :completed, "the appointment completed", :completed, source.status)
    pass("step 1: finished through the façade; the appointment is :completed")

    new = events(appointment.id) -- before
    expect!(length(new) == 1, "the finish wrote one audit row", 1, length(new))
    [event] = new

    expect!(
      to_string(event.action) == "complete",
      "the row is the appointment's complete",
      "complete",
      event.action
    )

    expect!(
      to_string(event.resource) == "Elixir.ClinicDemo.Scheduling.Appointment",
      "the row is under the appointment",
      "ClinicDemo.Scheduling.Appointment",
      event.resource
    )

    facade_rows = Enum.count(events(appointment.id), &(to_string(&1.resource) =~ "Fhir"))
    expect!(facade_rows == 0, "no audit row under the façade", 0, facade_rows)

    pass(
      "step 1: one audit row, #{event.action} on #{inspect(event.resource)} at #{event.occurred_at}; none under the façade"
    )

    instance = instance!(appointment.id)
    open = Enum.filter(tasks(instance.id), &(&1.status in [:open, :claimed]))

    expect!(
      Enum.map(open, & &1.node_id) == ["Consult"],
      "the visit's process waits at Consult",
      ["Consult"],
      Enum.map(open, & &1.node_id)
    )

    trail = process_trail(instance.id)
    expect!("CheckIn" in trail, "the process trail passed check-in", "CheckIn", trail)

    pass(
      "step 1: BPMN step: instance #{instance.id} at Consult (\"See the patient\"); trail #{Enum.join(Enum.uniq(trail), " > ")}"
    )
  end

  defp step_2(vet, patient) do
    appointment = book!(vet, patient, DateTime.utc_now() |> DateTime.truncate(:second))
    before = Scheduling.get_appointment!(appointment.id, actor: @staff)
    events_before = events(appointment.id)

    {:error, %Ash.Error.Invalid{errors: [error]}} =
      Fhir.set_encounter_status(appointment.id, :arrived, actor: @staff)

    expect!(
      match?(%Ash.Error.Changes.InvalidAttribute{field: :status, value: :arrived}, error),
      "an InvalidAttribute on :status with the value :arrived",
      "status / :arrived",
      {Map.get(error, :field), Map.get(error, :value)}
    )

    message = Exception.message(error)

    expect!(
      message =~ ":status cannot be set to :arrived",
      "the refusal names the attribute and the value",
      ":status / :arrived",
      message
    )

    expect!(
      message =~ "visit process's check-in",
      "the refusal gives the façade's because:",
      "the because: text",
      message
    )

    after_ = Scheduling.get_appointment!(appointment.id, actor: @staff)

    expect!(
      after_.status == :scheduled and after_.valid_at == before.valid_at,
      "the appointment is unchanged",
      before.status,
      after_.status
    )

    expect!(
      events(appointment.id) == events_before,
      "no audit row was written",
      length(events_before),
      length(events(appointment.id))
    )

    pass("step 2: set status :arrived refused: #{error.message}")
  end

  # --- fixtures ----------------------------------------------------------------------------

  defp hire!(role, name) do
    Scheduling.hire_clinician!(
      %{full_name: name, role: role, license_number: "ON-#{:rand.uniform(899_999) + 100_000}"},
      actor: @staff
    )
  end

  defp patient!(unique) do
    Scheduling.register_patient!(
      %{
        name: "Demo Animal #{unique}",
        species: :cat,
        microchip_number: "9#{String.pad_leading("#{unique}", 14, "0")}",
        owner_email: "fhir-demo-#{unique}@example.com"
      },
      actor: @staff
    )
    # Check-in requires a recorded weight (the appointment rules' checkin_requires_weight).
    |> Scheduling.record_weight!(Decimal.new("4.2"), actor: @staff)
  end

  defp book!(vet, patient, as_of) do
    Scheduling.book_appointment!(
      %{
        patient_id: patient.id,
        clinician_id: vet.id,
        scheduled_at:
          DateTime.utc_now() |> DateTime.add(3600, :second) |> DateTime.truncate(:second),
        duration_minutes: 30,
        reason: "Annual check",
        severity: 2
      },
      actor: @staff,
      as_of: as_of
    )
  end

  defp check_in!(appointment, nurse) do
    instance = instance!(appointment.id)

    task =
      Enum.find(tasks(instance.id), &(&1.node_id == "CheckIn" and &1.status in [:open, :claimed]))

    expect!(task != nil, "the visit's process has an open check-in task", "CheckIn", nil)
    {:ok, _} = AshBpmn.complete_task(task, outcome: :arrived, actor: %{id: nurse.id})
  end

  defp instance!(appointment_id) do
    Visits.Instance
    |> Ash.Query.filter(subject_id == ^appointment_id)
    |> Ash.read_one!(authorize?: false)
  end

  defp tasks(instance_id) do
    Visits.HumanTask
    |> Ash.Query.for_read(:read)
    |> Ash.Query.filter(instance_id == ^instance_id)
    |> Ash.read!(authorize?: false)
  end

  defp process_trail(instance_id) do
    Visits.ProcessEvent
    |> Ash.Query.filter(instance_id == ^instance_id and not is_nil(node_id))
    |> Ash.Query.sort(recorded_at: :asc)
    |> Ash.read!(authorize?: false)
    |> Enum.map(& &1.node_id)
  end

  defp events(record_id) do
    Event
    |> Ash.Query.filter(record_id == ^record_id)
    |> Ash.Query.sort(id: :asc)
    |> Ash.read!(authorize?: false)
  end

  # --- checks ------------------------------------------------------------------------------

  defp pass(message), do: IO.puts("PASS  " <> message)

  defp expect!(true, _what, _expected, _seen), do: :ok

  defp expect!(_, what, expected, seen),
    do: raise("FAIL  #{what}: expected #{inspect(expected)}, saw #{inspect(seen)}")
end

FhirFacadeDemo.run()
