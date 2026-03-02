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

  def application do
    [
      mod: {Life.Application, []},
      extra_applications: [:logger]
    ]
  end

  defp deps do
    [
      {:ex_ncurses, "~> 0.3.1"},
      {:ratatouille, "~> 0.5.0"}
    ]
  end
end
