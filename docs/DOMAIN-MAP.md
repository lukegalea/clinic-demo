# Domain map

One generated artifact: the bounded contexts, their planes, substrates and
relationships, rendered by `mix ash_agent.domain_map` from
`docs/domain-map.json` and the registered domains. Everything between the
region markers is generated — edit the JSON or the declarations and re-run
the task, never the regions.

## The planes

The planes are the capability groupings the contexts belong to; the graph
below is generated from the JSON.

<!-- domain-map:graph:start -->

```mermaid
flowchart LR

  subgraph clinic["Clinic"]
    ctx_scheduling["Scheduling<br/>11 resources"]
    ctx_fhir["FHIR<br/>4 resources"]
    ctx_finance["Finance<br/>1 resources"]
  end
  subgraph rules-and-processes["Rules and processes"]
    ctx_planning["Planning<br/>5 resources"]
    ctx_decisions["Decisions<br/>2 resources"]
    ctx_visits["Visits<br/>6 resources"]
  end
  subgraph evidence["Evidence"]
    ctx_events["Events<br/>1 resources"]
    ctx_judgments["Judgments<br/>2 resources"]
    ctx_business-events["Business events<br/>5 resources"]
    ctx_compliance["Compliance<br/>18 resources"]
  end
  subgraph spikes["Spikes"]
    ctx_spikes["Spikes<br/>1 resources"]
  end

  ctx_visits -->|"1 rel"| ctx_scheduling
```

<!-- domain-map:graph:end -->

## Bounded contexts

<!-- domain-map:contexts:start -->

| Context | Plane | Domain | Mission |
|---|---|---|---|
| [Scheduling](#scheduling) | Clinic | `ClinicDemo.Scheduling` | Appointment scheduling for a small veterinary clinic: patients (the animals), clinicians and the appointments that join them, plus mobile visits and the weekly roster. Every function the rest of the app calls is generated from an action. |
| [FHIR](#fhir) | Clinic | `ClinicDemo.Fhir` | The scheduling resources in a second vocabulary, named after HL7 FHIR R4. Façades with no table: reads and named writes run the scheduling resource's own actions as the caller, so its policies, state machine and audit log decide. |
| [Planning](#planning) | Rules and processes | `ClinicDemo.Planning` | The clinic's weekly staffing planner: a constraint-solving proposal kernel on `ash_planning`. A candidate is inert until the clinic manager and the head vet both sign it off and it is applied after a freshness recheck. The solver never changes a booking. |
| [Finance](#finance) | Clinic | `ClinicDemo.Finance` | The clinic's money: charges recognized when a visit completes, in the same transaction, and the as-of reads the revenue view is built on. |
| [Decisions](#decisions) | Rules and processes | `ClinicDemo.Decisions` | The clinic's business rules, held as DMN and evaluated rather than compiled in. A decision decides; it never acts, validates or authorizes. |
| [Visits](#visits) | Rules and processes | `ClinicDemo.Visits` | The appointment lifecycle as a BPMN process, from the phone call to discharge. The graph orchestrates; it never decides, validates or authorizes: every service task is an ordinary scheduling code-interface call. |
| [Events](#events) | Evidence | `ClinicDemo.Events` | Audit visibility: read-only access to the `ash_events` event log, which every wrapped action appends to in the same transaction as its write. |
| [Spikes](#spikes) | Spikes | `ClinicDemo.Spikes` | Throwaway experiments. Nothing in this domain is part of the clinic; the System One spike has no data layer and is not called by the application. |
| [Judgments](#judgments) | Evidence | `ClinicDemo.Judgments` | The clinic's judgment pipeline: recorded observations and the temporal facts they admit. Replaying the event log rebuilds the ledger without consulting any model. |
| [Business events](#business-events) | Evidence | `ClinicDemo.BusinessEvents` | The clinic's value ledger: the discrete business events the visit lifecycle produces, the mappings that shape them, and the artifacts those mappings are published as. |
| [Compliance](#compliance) | Evidence | `AshCompliance.Domain` | The `ash_compliance` control plane, hosted for the clinic's one fixed organization: rule-set revisions drafted, validated, approved and activated, then compiled into the policy bundle appointment status is evaluated against. |

<!-- domain-map:contexts:end -->
### Scheduling

<a name="scheduling"></a>

<!-- domain-map:context:scheduling:start -->

Plane: **Clinic** · Domain: `ClinicDemo.Scheduling`

Appointment scheduling for a small veterinary clinic: patients (the animals), clinicians and the appointments that join them, plus mobile visits and the weekly roster. Every function the rest of the app calls is generated from an action.

**Ubiquitous language**

| Term | Meaning |
|---|---|
| **Patient** | The animal being seen. |
| **Clinician** | Who sees the patient. |
| **Appointment** | A patient booked with a clinician at a time. Its lifecycle is a state machine: scheduled, checked in, completed, cancelled or no-show. |
| **VisitRequest** | A mobile visit asked for; temporal, and scheduled only by applying a plan. |
| **Availability** | When a clinician can work; temporal, read as of a knowledge cutoff. |
| **Shift** | A worked shift, created only when a person applies a roster candidate. |
| **Assignment** | An appointment placed on a shift, created with it when a roster candidate is applied. |

**Resources** — 11 introspected

| Resource | Description | Aggregates | Calculations |
|---|---|---|---|
| `ClinicDemo.Scheduling.Appointment` | — | 0 | 8 |
| `ClinicDemo.Scheduling.AppointmentType` | — | 0 | 0 |
| `ClinicDemo.Scheduling.Assignment` | — | 0 | 0 |
| `ClinicDemo.Scheduling.Availability` | — | 0 | 0 |
| `ClinicDemo.Scheduling.Clinician` | — | 1 | 0 |
| `ClinicDemo.Scheduling.Patient` | — | 3 | 3 |
| `ClinicDemo.Scheduling.ServiceLocation` | — | 0 | 0 |
| `ClinicDemo.Scheduling.Shift` | — | 0 | 1 |
| `ClinicDemo.Scheduling.ShiftTemplate` | — | 0 | 0 |
| `ClinicDemo.Scheduling.TravelMatrix` | — | 0 | 0 |
| `ClinicDemo.Scheduling.VisitRequest` | — | 0 | 0 |


<!-- domain-map:context:scheduling:end -->


### FHIR

<a name="fhir"></a>

<!-- domain-map:context:fhir:start -->

Plane: **Clinic** · Domain: `ClinicDemo.Fhir` · Packages: `ash_strangler`

The scheduling resources in a second vocabulary, named after HL7 FHIR R4. Façades with no table: reads and named writes run the scheduling resource's own actions as the caller, so its policies, state machine and audit log decide.

**Ubiquitous language**

| Term | Meaning |
|---|---|
| **Patient** | The FHIR name over `Scheduling.Patient`. |
| **Practitioner** | The FHIR name over `Scheduling.Clinician`. |
| **Location** | The FHIR name over `Scheduling.ServiceLocation`. |
| **Encounter** | The FHIR name over `Scheduling.Appointment`. |
| **Façade** | A resource over resources (`AshStrangler.Facade`): no table, and one record per fact, on the source. |

**Resources** — 4 introspected

| Resource | Description | Aggregates | Calculations |
|---|---|---|---|
| `ClinicDemo.Fhir.Encounter` | — | 0 | 0 |
| `ClinicDemo.Fhir.Location` | — | 0 | 0 |
| `ClinicDemo.Fhir.Patient` | — | 0 | 0 |
| `ClinicDemo.Fhir.Practitioner` | — | 0 | 0 |


<!-- domain-map:context:fhir:end -->


### Planning

<a name="planning"></a>

<!-- domain-map:context:planning:start -->

Plane: **Rules and processes** · Domain: `ClinicDemo.Planning` · Packages: `ash_planning`

The clinic's weekly staffing planner: a constraint-solving proposal kernel on `ash_planning`. A candidate is inert until the clinic manager and the head vet both sign it off and it is applied after a freshness recheck. The solver never changes a booking.

**Ubiquitous language**

| Term | Meaning |
|---|---|
| **Run** | One solve request: preparation, solve, completion and optimality kept as separate axes. |
| **Candidate** | One proposed plan, with check, freshness and disposition axes. |
| **ModelVersion** | An immutable, content-hashed model, checker and validator. |
| **Binding** | Temporal: which pinned definitions answer a model key and purpose. |
| **CheckResult** | The checker's verdict and the independent validator's, recorded separately. |
| **Four eyes** | The BPMN human-task pair (manager and head vet) a candidate needs before it is applied. |

**Resources** — 5 introspected

| Resource | Description | Aggregates | Calculations |
|---|---|---|---|
| `ClinicDemo.Planning.Binding` | — | 0 | 0 |
| `ClinicDemo.Planning.Candidate` | — | 0 | 0 |
| `ClinicDemo.Planning.CheckResult` | — | 0 | 0 |
| `ClinicDemo.Planning.ModelVersion` | — | 0 | 0 |
| `ClinicDemo.Planning.Run` | — | 0 | 0 |


<!-- domain-map:context:planning:end -->


### Finance

<a name="finance"></a>

<!-- domain-map:context:finance:start -->

Plane: **Clinic** · Domain: `ClinicDemo.Finance`

The clinic's money: charges recognized when a visit completes, in the same transaction, and the as-of reads the revenue view is built on.

**Ubiquitous language**

| Term | Meaning |
|---|---|
| **Charge** | Money recognized by `Appointment.complete`, from its recognized-at instant onward. |
| **Recognition** | The after-action hook on completing an appointment that records the charge. |
| **Revenue at T** | An as-of read: what the clinic had recognized by instant T. |

**Resources** — 1 introspected

| Resource | Description | Aggregates | Calculations |
|---|---|---|---|
| `ClinicDemo.Finance.Charge` | — | 0 | 0 |


<!-- domain-map:context:finance:end -->


### Decisions

<a name="decisions"></a>

<!-- domain-map:context:decisions:start -->

Plane: **Rules and processes** · Domain: `ClinicDemo.Decisions` · Packages: `ash_decisions`

The clinic's business rules, held as DMN and evaluated rather than compiled in. A decision decides; it never acts, validates or authorizes.

**Ubiquitous language**

| Term | Meaning |
|---|---|
| **DecisionTable** | A DMN document, versioned: draft, published, retired. |
| **Evaluation** | Append-only evidence of what an invoked decision saw and decided. |
| **appointment.triage** | The decision that says how urgently an animal needs to be seen. |

**Resources** — 2 introspected

| Resource | Description | Aggregates | Calculations |
|---|---|---|---|
| `ClinicDemo.Decisions.DecisionTable` | — | 0 | 0 |
| `ClinicDemo.Decisions.Evaluation` | — | 0 | 1 |


<!-- domain-map:context:decisions:end -->


### Visits

<a name="visits"></a>

<!-- domain-map:context:visits:start -->

Plane: **Rules and processes** · Domain: `ClinicDemo.Visits` · Packages: `ash_bpmn`

The appointment lifecycle as a BPMN process, from the phone call to discharge. The graph orchestrates; it never decides, validates or authorizes: every service task is an ordinary scheduling code-interface call.

**Ubiquitous language**

| Term | Meaning |
|---|---|
| **Process** | A deployed BPMN definition (`appointment_visit`). |
| **Instance** | One run of the process for one appointment. |
| **Token** | Where an instance is in the graph. |
| **HumanTask** | A step waiting on a person, offered to candidates from the real clinician table. |
| **Invoker** | The host callback that runs a service task as a scheduling call. |

**Resources** — 6 introspected

| Resource | Description | Aggregates | Calculations |
|---|---|---|---|
| `ClinicDemo.Visits.HumanTask` | — | 0 | 3 |
| `ClinicDemo.Visits.Instance` | — | 0 | 2 |
| `ClinicDemo.Visits.Process` | — | 0 | 0 |
| `ClinicDemo.Visits.ProcessEvent` | — | 0 | 0 |
| `ClinicDemo.Visits.TaskCandidate` | — | 0 | 0 |
| `ClinicDemo.Visits.Token` | — | 0 | 0 |


<!-- domain-map:context:visits:end -->


### Events

<a name="events"></a>

<!-- domain-map:context:events:start -->

Plane: **Evidence** · Domain: `ClinicDemo.Events` · Packages: `ash_events`

Audit visibility: read-only access to the `ash_events` event log, which every wrapped action appends to in the same transaction as its write.

**Ubiquitous language**

| Term | Meaning |
|---|---|
| **Event** | One audit row, written by ash_events beside the action's own write. |
| **Wrapped action** | An action on a resource carrying `AshEvents.Events`, so it is logged. |
| **Event log** | The append-only table behind the /events surface. |

**Resources** — 1 introspected

| Resource | Description | Aggregates | Calculations |
|---|---|---|---|
| `ClinicDemo.Events.Event` | — | 0 | 1 |


<!-- domain-map:context:events:end -->


### Spikes

<a name="spikes"></a>

<!-- domain-map:context:spikes:start -->

Plane: **Spikes** · Domain: `ClinicDemo.Spikes`

Throwaway experiments. Nothing in this domain is part of the clinic; the System One spike has no data layer and is not called by the application.

**Ubiquitous language**

| Term | Meaning |
|---|---|
| **SystemOneSpike** | Spike 0: typed questions to local decision models about synthetic clinical text, with the answers measured. |
| **Synthetic text** | Made-up clinical notes; no real patient data. |
| **Spike** | An experiment kept for its write-up, not for use. |

**Resources** — 1 introspected

| Resource | Description | Aggregates | Calculations |
|---|---|---|---|
| `ClinicDemo.SystemOneSpike` | — | 0 | 0 |


<!-- domain-map:context:spikes:end -->


### Judgments

<a name="judgments"></a>

<!-- domain-map:context:judgments:start -->

Plane: **Evidence** · Domain: `ClinicDemo.Judgments` · Packages: `ash_judgments`

The clinic's judgment pipeline: recorded observations and the temporal facts they admit. Replaying the event log rebuilds the ledger without consulting any model.

**Ubiquitous language**

| Term | Meaning |
|---|---|
| **Observation** | One append-only judgment, with the digest of the input the decision saw. |
| **Fact** | A temporal fact admitted from an observation, citing it. |
| **Triage** | The admission path: record the observation, then admit the patient-acuity fact, inside the `record_triage` action. |
| **State digest** | The hash of the input a judgment saw. |

**Resources** — 2 introspected

| Resource | Description | Aggregates | Calculations |
|---|---|---|---|
| `ClinicDemo.Judgments.Fact` | — | 0 | 3 |
| `ClinicDemo.Judgments.Observation` | — | 0 | 0 |


<!-- domain-map:context:judgments:end -->


### Business events

<a name="business-events"></a>

<!-- domain-map:context:business-events:start -->

Plane: **Evidence** · Domain: `ClinicDemo.BusinessEvents` · Packages: `ash_discrete_business_events`

The clinic's value ledger: the discrete business events the visit lifecycle produces, the mappings that shape them, and the artifacts those mappings are published as.

**Ubiquitous language**

| Term | Meaning |
|---|---|
| **Ledger** | The append-only, chained, delivery-idempotent business-event log. |
| **SimulationEvent** | The ledger's simulation twin, which keeps simulated events apart from real ones. |
| **MappingVersion** | A versioned, content-hashed mapping artifact; every ledger row's provenance points into one. |
| **ValueProjection** | The real value fold the ledger feeds. |
| **Mapping rule** | One of the six declared events: booked, triaged, completed, cancelled, no-show, written off. |

**Resources** — 5 introspected

| Resource | Description | Aggregates | Calculations |
|---|---|---|---|
| `ClinicDemo.BusinessEvents.Ledger` | — | 0 | 0 |
| `ClinicDemo.BusinessEvents.Ledger.SimulationEvent` | — | 0 | 0 |
| `ClinicDemo.BusinessEvents.MappingVersion` | — | 0 | 0 |
| `ClinicDemo.BusinessEvents.SimValueProjection` | — | 0 | 0 |
| `ClinicDemo.BusinessEvents.ValueProjection` | — | 0 | 0 |


<!-- domain-map:context:business-events:end -->


### Compliance

<a name="domain"></a>

<!-- domain-map:context:compliance:start -->

Plane: **Evidence** · Domain: `AshCompliance.Domain` · Packages: `ash_compliance`

The `ash_compliance` control plane, hosted for the clinic's one fixed organization: rule-set revisions drafted, validated, approved and activated, then compiled into the policy bundle appointment status is evaluated against.

**Ubiquitous language**

| Term | Meaning |
|---|---|
| **RuleSetRevision** | A draft of the compliance rules that moves through validate, approve and activate. |
| **PolicyBundle** | The compiled, active rules an evaluation uses. |
| **Status** | An appointment's compliance status, evaluated in memory against the active bundle. |

**Resources** — 18 introspected

| Resource | Description | Aggregates | Calculations |
|---|---|---|---|
| `AshCompliance.Resources.AccessReviewCampaign` | — | 0 | 0 |
| `AshCompliance.Resources.AccessReviewDecision` | — | 0 | 0 |
| `AshCompliance.Resources.AccessReviewRow` | — | 0 | 0 |
| `AshCompliance.Resources.ApprovalAttempt` | — | 0 | 0 |
| `AshCompliance.Resources.Catalog` | — | 0 | 0 |
| `AshCompliance.Resources.CatalogVersion` | — | 0 | 1 |
| `AshCompliance.Resources.ComplianceEvaluation` | — | 0 | 0 |
| `AshCompliance.Resources.Control` | — | 0 | 0 |
| `AshCompliance.Resources.ControlMapping` | — | 0 | 0 |
| `AshCompliance.Resources.ControlRevision` | — | 0 | 1 |
| `AshCompliance.Resources.EvidenceArtifact` | — | 0 | 0 |
| `AshCompliance.Resources.Finding` | — | 0 | 0 |
| `AshCompliance.Resources.PolicyBundle` | — | 0 | 1 |
| `AshCompliance.Resources.PolicyOverride` | — | 0 | 2 |
| `AshCompliance.Resources.Profile` | — | 0 | 0 |
| `AshCompliance.Resources.ProfileRevision` | — | 0 | 1 |
| `AshCompliance.Resources.RuleSetRevision` | — | 0 | 0 |
| `AshCompliance.Resources.TenantPolicySet` | — | 0 | 0 |


<!-- domain-map:context:compliance:end -->

## Substrate packages

<!-- domain-map:substrates:start -->

| Package | Kind | Locked as | Context | Role |
|---|---|---|---|
| `ash_bpmn` | first-party | git @ 0e6d1869 | [Visits](#visits) | BPMN engine for the visit process. |
| `ash_decisions` | first-party | git @ 1a01808e | [Decisions](#decisions) | DMN decisions and their evaluations. |
| `ash_planning` | first-party | git @ 7f320d89 | [Planning](#planning) | The proposal kernel the staffing planner is built on. |
| `ash_strangler` | first-party | git @ 97836bbe | [FHIR](#fhir) | Façades for the FHIR vocabulary. |
| `ash_events` | first-party | git @ 1e784790 | [Events](#events) | The audit event log. |
| `ash_judgments` | first-party | git @ a5aa6600 | [Judgments](#judgments) | Judgment ledger and temporal facts. |
| `ash_discrete_business_events` | first-party | git @ ed10420f | [Business events](#business-events) | The business-event ledger. |
| `ash_compliance` | first-party | git @ 7bd744f3 | [Compliance](#compliance) | The compliance control plane. |

<!-- domain-map:substrates:end -->

## Context relationships

<!-- domain-map:signals:start -->

No declared signals cross the registered domains: no resource in `:ash_domains` declares
an `emit` on an action, and none declares a `signals_in` listener. The map renders the
table the day one does.
**Bounded-context edges**

| From | Pattern | To | Note |
|---|---|---|---|


<!-- domain-map:signals:end -->

## Adopted platform

<!-- domain-map:adopted:start -->

| Package | Role |
|---|---|
| `ash_agent_tools` | Read-only introspection for agents: describe, validate, search, context, and this map. |

<!-- domain-map:adopted:end -->

## Staying current

Run `mix ash_agent.domain_map` after changing `docs/domain-map.json` or the
registered domains, and commit the result. CI runs the same task with
`--check` and fails when the regions disagree with either.
