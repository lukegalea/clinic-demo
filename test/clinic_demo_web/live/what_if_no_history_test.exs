defmodule ClinicDemoWeb.WhatIfNoHistoryTest do
  @moduledoc """
  A schedule with no history behind it has no completion rate to simulate from. The
  what-if says so; it does not show a difference of zero.
  """

  use ClinicDemoWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias ClinicDemo.Scheduling
  alias ClinicDemo.Scheduling.AppointmentType

  @staff %{id: "00000000-0000-0000-0000-0000000000d8", role: :veterinarian}

  test "a visit with no history to simulate from leaves nothing to compare", %{conn: conn} do
    ClinicDemo.BusinessEvents.install!()

    {:ok, vet} =
      Scheduling.hire_clinician(
        %{
          full_name: "Dr. Quiet Vet",
          role: :veterinarian,
          license_number: "ON-#{:rand.uniform(899_999) + 100_000}"
        },
        actor: @staff
      )

    {:ok, patient} =
      Scheduling.register_patient(
        %{
          name: "Quiet Animal",
          species: :dog,
          owner_email: "quiet-#{System.unique_integer([:positive])}@example.com"
        },
        actor: @staff
      )

    type =
      AppointmentType
      |> Ash.Changeset.for_create(:create, %{
        name: "Quiet Visit #{System.unique_integer([:positive])}",
        base_price: Decimal.new("90"),
        default_duration_minutes: 30
      })
      |> Ash.create!(authorize?: false)

    {:ok, _} =
      Scheduling.book_appointment(
        %{
          patient_id: patient.id,
          clinician_id: vet.id,
          appointment_type_id: type.id,
          scheduled_at:
            DateTime.utc_now() |> DateTime.add(3 * 86_400, :second) |> DateTime.truncate(:second),
          duration_minutes: 30,
          reason: "No history walk",
          severity: 2
        },
        actor: @staff
      )

    {:ok, view, _html} = live(conn, ~p"/revenue")
    render_click(view, "what-if")
    render_async(view, 30_000)

    assert has_element?(view, "#what-if-empty")
    refute has_element?(view, "[data-testid=what-if-mean]")
    refute has_element?(view, "#what-if [data-testid=sim-badge]")
  end
end
