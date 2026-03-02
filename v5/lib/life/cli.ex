defmodule Life.CLI do
  def start_console do
    with {:ok, width} <- :io.columns(),
         {:ok, height} <- :io.rows() do
      start_console(ceil(max(8, width) / 2 - 2), ceil(max(8, height - 6)))
    else
      _ -> start_console(8, 8)
    end
  end

  def start_console(width, height) do
    {:ok, pid} = Life.create(width, height)
    {:ok, game_id} = GenServer.call(pid, {:get, :game_id})
    {:ok, _} = Life.CLI.ConsoleObserver.start(game_id)
    :ok = GenServer.call(pid, :start)
  end

  def start_ncurses do
    Life.CLI.NcursesObserver.start()
  end

  def start_ratatouille do
    Life.CLI.RatatouilleObserver.start()
  end
  
  def start do
    start_ratatouille()
  end
end
