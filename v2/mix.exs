defmodule Life.MixProject do
  use Mix.Project

  def project do
    [
      app: :life,
      version: "0.1.0",
      elixir: "~> 1.10",
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      mod: {Life.Application, []},
      extra_applications: [:logger]
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      {:ecto, "~> 3.2"},
      {:etso, "~> 0.1"},
      {:erleans, github: "erleans/erleans", ref: "6bb6e3d"},
      {:opentelemetry_api,
       github: "open-telemetry/opentelemetry-erlang-api", ref: "48da648", override: true}
    ]
  end
end
