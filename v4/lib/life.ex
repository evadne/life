defmodule Life do
  def create(width, height) do
    supervisor = Life.DynamicSupervisor
    server = {Life.GameServer, [width: width, height: height]}
    DynamicSupervisor.start_child(supervisor, server)
  end
end
