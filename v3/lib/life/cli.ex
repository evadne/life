defmodule Life.CLI do
  def start do
    with {:ok, width} <- :io.columns(),
         {:ok, height} <- :io.rows() do
      start(ceil(max(8, width / 2 - 4)), ceil(max(8, height - 4)))
    else
      _ -> start(8, 8)
    end
  end

  def start(width, height) do
    {:ok, pid} = Life.create(width, height)
    {:ok, game_id} = GenServer.call(pid, {:get, :game_id})
    {:ok, _} = Life.GameObserver.start_link(game_id)
    :ok = GenServer.call(pid, :start)
  end
end
