defmodule Life.Application do
  @moduledoc false
  use Application

  def start(_type, _args) do
    children = [
      {Registry, name: Life.Registry, keys: :unique},
      {DynamicSupervisor, strategy: :one_for_one, name: Life.DynamicSupervisor},
      {Task.Supervisor, name: Life.TaskSupervisor}
    ]

    opts = [strategy: :one_for_one, name: Life.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
