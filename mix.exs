defmodule ClinicDemo.MixProject do
  use Mix.Project

  def project do
    [
      app: :clinic_demo,
      version: "0.1.0",
      # runtime.exs uses 1.20 regex modifiers (~r"..."E) and the boxic_*
      # packages already require ~> 1.20.
      elixir: "~> 1.20",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps(),
      docs: docs(),
      compilers: [:phoenix_live_view] ++ Mix.compilers(),
      consolidate_protocols: Mix.env() != :dev,
      listeners: [Phoenix.CodeReloader] ++ clarity_listener(),
      usage_rules: usage_rules(),

      # The one known finding — injected by `use AshBpmn.Web.DesignerLive` —
      # is documented in the ignore file rather than suppressed inline.
      dialyzer: [ignore_warnings: ".dialyzer_ignore.exs", plt_add_apps: [:mix]]
    ]
  end

  # The generated half of AGENTS.md (everything between the usage-rules
  # markers). This config is the source of truth: `mix usage_rules.sync --yes`
  # rewrites that block from it and drops any package it does not list, and
  # scripts/usage-rules-check.sh (CI and precommit) fails when the committed
  # file and a fresh sync disagree. The sync only sees top-level deps, so
  # transitive ones (ash_rules, ash_events_projections) cannot be listed here
  # without declaring them. ash_open_lineage was one until the planning kernel
  # needed its snapshot contract pinned: it is declared below now, so it syncs.
  #
  # Phoenix's rules are inlined: short, and relevant to every web change. The
  # Ash family is linked rather than inlined (same trade as ash_enterprise: a
  # pointer instead of ~130k chars of always-loaded content). The regex takes
  # every top-level ash_* dep that ships rules, so a new one cannot miss
  # AGENTS.md the way ash_a2ui did; deps without rules are skipped.
  defp usage_rules do
    [
      file: "AGENTS.md",
      usage_rules: [
        :phoenix,
        {:ash, link: :markdown},
        {~r/^ash_/, link: :markdown},
        {:usage_rules, link: :markdown}
      ]
    ]
  end

  # Configuration for the OTP application.
  #
  # Type `mix help compile.app` for more information.
  def application do
    [
      mod: {ClinicDemo.Application, []},
      extra_applications: [:logger, :runtime_tools]
    ]
  end

  def cli do
    [
      preferred_envs: [precommit: :test]
    ]
  end

  # Specifies which paths to compile per environment.
  #
  # lib/clinic_demo_web/storybook.ex `use`s phoenix_storybook, a dev-only
  # dep — compiling it in test/prod (where the dep is not fetched) fails.
  # The router's storybook scope is gated on :dev_routes, so nothing
  # references the module outside dev; `without_storybook/1` keeps it out
  # of the compile set in those envs.
  defp elixirc_paths(:dev), do: ["lib"]
  defp elixirc_paths(:test), do: without_storybook(["lib", "test/support"])
  defp elixirc_paths(_), do: without_storybook(["lib"])

  # Expand the "lib" directory into explicit .ex files minus the storybook
  # backend. Both glob shapes are listed because `**` matching zero path
  # segments (i.e. files directly under lib/) varies by implementation;
  # Enum.uniq/1 collapses the overlap.
  defp without_storybook(paths) do
    (paths
     |> Enum.flat_map(fn
       "lib" -> Path.wildcard("lib/**/*.ex") ++ Path.wildcard("lib/*.ex")
       path -> [path]
     end)
     |> Enum.uniq()) -- ["lib/clinic_demo_web/storybook.ex"]
  end

  # Specifies your project dependencies.
  #
  # Type `mix help deps` for examples and options.
  defp deps do
    [
      {:phoenix, "~> 1.8.14"},
      {:phoenix_ecto, "~> 4.5"},
      {:ecto_sql, "~> 3.13"},
      {:postgrex, ">= 0.0.0"},
      {:phoenix_html, "~> 4.1"},
      {:phoenix_live_reload, "~> 1.2", only: :dev},
      {:phoenix_live_view, "~> 1.2.0"},
      {:phoenix_live_dashboard, "~> 0.8.0"},
      # Component storybook, mounted at /storybook behind Mix.env() == :dev.
      # Unconditional (like Clarity) — the router's import needs the module
      # in the code path at compile time regardless of the route guard, and
      # `if Mix.env()` in a module body still expands macros in dead branches.
      {:phoenix_storybook, "~> 1.5"},
      {:lazy_html, ">= 0.1.0", only: :test},
      {:esbuild, "~> 0.10", runtime: Mix.env() == :dev},
      {:tailwind, "~> 0.5", runtime: Mix.env() == :dev},
      {:heroicons,
       github: "tailwindlabs/heroicons",
       tag: "v2.2.0",
       sparse: "optimized",
       app: false,
       compile: false,
       depth: 1},
      {:telemetry_metrics, "~> 1.0"},
      {:telemetry_poller, "~> 1.0"},
      {:jason, "~> 1.2"},
      {:dns_cluster, "~> 0.2.0"},
      {:bandit, "~> 1.5"},

      # Ash. The domain model this demo exists to introspect. 3.34 is the
      # temporal-resources line: `Appointment` is a temporal resource (board
      # time travel reads it "as of" an instant), which needs this Ash plus an
      # ash_postgres that can split periods on PostgreSQL 18.
      {:ash, "~> 3.39"},
      {:ash_postgres, "~> 2.14"},

      # The Appointment lifecycle as a formal machine: transitions declared
      # on the resource, checked by Ash. One authority for what states a
      # visit may move between; the BPMN graph orchestrates when.
      {:ash_state_machine, "~> 0.2.13"},

      # Decisions and process, the two halves of the rules layer. A DMN table
      # says how urgent an appointment is; a BPMN graph says what happens to it
      # between booking and discharge. Both are runtime dependencies — they are
      # the application, not a tool pointed at it.
      {:ash_decisions, github: "lukegalea/ash_decisions"},
      {:ash_bpmn, github: "lukegalea/ash_bpmn"},

      # Operator-defined compliance: rule bundles (via ash_rules) compiled
      # into immutable policy bundles that guard the appointment state
      # machine's transitions, plus the web surface (RulesetEditorLive) that
      # lets an operator author them.
      {:ash_compliance, github: "lukegalea/ash_compliance"},

      # The event log behind /events. Declared directly (not just ridden in
      # via ash_compliance) because host resources extend it: the audit
      # resource is an AshEvents.EventLog, and the story resources carry
      # AshEvents.Events so their actions append to the log.
      #
      # On the `temporal-as-of-support-0.7` branch (same 0.7 line) rather than
      # hex: `Appointment` is a temporal resource now, and the wrappers there
      # declare `temporal_safe?/1` and capture each write's `as_of` into the
      # event metadata (ash_events#103), so the audit log records the instant
      # a back-dated write took effect at instead of only the wall clock.
      # `override: true` because ash_events_projections (via ash_compliance)
      # resolves its own hex ash_events; one package cannot resolve from both.
      {:ash_events,
       github: "lukegalea/ash_events", branch: "temporal-as-of-support-0.7", override: true},

      # The judgment pipeline's substrate (P4-S4): the observation ledger
      # and the temporal materialised-facts fragments the clinic's first
      # facts host is built from. main because C1 (the materialiser's
      # evidence assertion, aeebd86) is the API this wiring exists to ride
      # — the hex ladder has not caught up yet.
      {:ash_judgments, github: "lukegalea/ash_judgments"},

      # The value ledger (BPSim BD-1): the clinic's lifecycle moments become
      # canonical discrete business events — locked, chained, delivery-
      # idempotent — with mappings as versioned, content-hashed data.
      # Pins the same ash_events fork this app already pins (see above), so
      # resolution needs no further override.
      {:ash_discrete_business_events, github: "lukegalea/ash_discrete_business_events"},
      # The process engine's jobs. `oban_testing: :inline` means this demo never
      # starts a queue, but the shim still expects the modules to be loadable.
      {:oban, "~> 2.0"},

      # The planning kernel (weekly staffing roster): a constraint-solving
      # proposal kernel. Solverl is its optional MiniZinc adapter, declared
      # here because the clinic uses it. ash_open_lineage is pinned to the
      # snapshot value contract (CanonicalJSON + digest) the kernel's
      # snapshots are built on; ash_compliance pulls it transitively, so the
      # first-party pin overrides.
      {:ash_planning, github: "lukegalea/ash_planning"},
      # Solverl starts erlexec with the app; config/runtime.exs makes sure $SHELL is set
      # for it (erlexec refuses to start without one).
      {:solverl, "~> 1.1"},
      {:ash_open_lineage,
       github: "lukegalea/ash_open_lineage",
       ref: "911f09517e0ebcad3c70c177fadcceb034e18a82",
       override: true},

      # The tool under demonstration. Dev and test only, and `runtime: false`:
      # it is a read-only introspection layer for agents, never part of the
      # running application. Test, because the planted-incident tests run
      # `AshAgentTools.Trace.explain/2` over a real failing booking's spans.
      {:ash_agent_tools,
       github: "lukegalea/ash_agent_tools", only: [:dev, :test], runtime: false},

      # The UI layer under demonstration: `a2ui` DSL blocks on the domain's
      # resources emit A2UI message streams, rendered in the browser by the
      # @a2ui/lit components through the LiveRenderer and the shipped JS
      # hook. Runtime dependency — it powers the app's interface.
      {:ash_a2ui, github: "lukegalea/ash_a2ui"},

      # The FHIR-named façades (ClinicDemo.Fhir): resources with no table over
      # the scheduling resources. Runtime: they are read by the application.
      {:ash_strangler, github: "lukegalea/ash_strangler"},

      # The operator section's helper agent: ash_ai's prompt actions carry
      # the interpreter, ReqLLM speaks to the model. The console degrades
      # honestly (surface buttons only) when no provider key is set.
      {:ash_ai, "~> 1.0"},
      # >= 1.29.0: the first release with EEF-CVE-2026-107685 fixed. Its
      # `evaluate` takes an uncatalogued TypeSafe model only as an inline
      # spec, which `ClinicDemo.TypeSafeWire` builds; < 1.30 until a newer
      # release is checked against that wiring.
      {:req_llm, ">= 1.29.0 and < 1.30.0"},
      # Declared explicitly: the calibration task's best-effort unload
      # POST goes through Req directly (it rides req_llm's resolution
      # already; declared because the task calls it).
      {:req, "~> 0.5"},

      # The operator section's introspection UI. Mounted unconditionally (an
      # operator tool, not a dev extra) so every env compiles the same
      # router; the CSP it needs stays scoped to its own pipeline.
      {:clarity, "~> 0.6"},
      # Clarity's diagram engine (ER/policy views) — optional to Clarity and
      # genuinely dev-only.
      {:ash_diagram, "~> 0.2", only: :dev},

      # Tidewave: an MCP server inside the running Phoenix dev server, so an
      # agent can project_eval with the app's own reflection APIs, read the
      # logs, and query the dev database. `runtime: false` rather than
      # `only: :dev` — a dev-only restriction on this package diverges from
      # the same package pulled unrestricted elsewhere — and the plug only
      # ever mounts inside `if code_reloading?`, i.e. dev.
      {:tidewave, "~> 0.9", runtime: false},

      # Ash's policy authorizer needs a SAT solver to compile policies.
      {:picosat_elixir, "~> 0.2"},

      # `Spark.Formatter` (wired up in .formatter.exs) needs sourceror to
      # keep Ash DSL sections in a stable order.
      {:sourceror, "~> 1.7", only: [:dev, :test]},
      {:usage_rules, "~> 1.1", only: [:dev], runtime: false},

      # Dev/test hygiene for CI: linting, type checking, docs and dependency
      # advisories.
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.34", only: :dev, runtime: false},
      {:mix_audit, ">= 0.0.0", only: [:dev, :test], runtime: false}
    ]
  end

  # Aliases are shortcuts or tasks specific to the current project.
  # For example, to install project dependencies and perform other setup tasks, run:
  #
  #     $ mix setup
  #
  # See the documentation for `Mix` for more info on aliases.
  defp aliases do
    [
      setup: ["deps.get", "ash.setup", "seed", "assets.setup", "assets.build"],
      seed: ["run priv/repo/seeds.exs"],
      reset: ["ash.reset", "seed"],
      test: ["ash.setup --quiet", "test"],
      "assets.setup": ["tailwind.install --if-missing", "esbuild.install --if-missing"],
      "assets.build": ["compile", "tailwind clinic_demo", "esbuild clinic_demo"],
      "assets.deploy": [
        "tailwind clinic_demo --minify",
        "esbuild clinic_demo --minify",
        "phx.digest"
      ],
      # scripts/iron-laws.sh runs the laws judge over what this change adds and
      # over the tree against its reviewed baseline. It sets MIX_ENV=dev for the
      # judge itself, since ash_agent_tools is dev-only. See docs/IRON-LAWS.md.
      precommit: [
        "compile --warnings-as-errors",
        "deps.unlock --unused",
        "format",
        "cmd scripts/iron-laws.sh",
        # Fails when AGENTS.md's generated block disagrees with a fresh
        # `mix usage_rules.sync` (also under MIX_ENV=dev).
        "cmd scripts/usage-rules-check.sh",
        "test"
      ]
    ]
  end

  # API documentation, built by CI's `mix docs` job.
  defp docs do
    [main: "readme", extras: ["README.md"]]
  end

  # Clarity's code-reload listener exists only in dev (the dep is only: :dev);
  # the list is compiled per env, so ask the code server what is loaded.
  defp clarity_listener do
    if Code.ensure_loaded?(Clarity.CodeReloader), do: [Clarity.CodeReloader], else: []
  end
end
