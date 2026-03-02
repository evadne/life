defmodule Life.CLI.NcursesObserver do
  use GenServer

  def start do
    GenServer.start(__MODULE__, [])
  end

  defmodule State do
    @type t :: %__MODULE__{
            pid: pid(),
            window: ExNcurses.window()
          }

    @enforce_keys ~w(pid window)a
    defstruct pid: nil, window: nil
  end

  @impl GenServer
  def init(_) do
    {:ok, window_dimensions, game_dimensions} = init_dimensions()
    {:ok, window} = init_ncurses(window_dimensions)
    {:ok, pid} = init_game(game_dimensions)
    {:ok, %State{pid: pid, window: window}}
  end

  defp format_game(statuses) do
    row_fun = fn {_, columns} ->
      columns
      |> Enum.sort_by(fn {{x, _}, _} -> x end)
      |> Enum.map(fn {{_, _}, v} -> v end)
    end

    statuses
    |> Enum.group_by(fn {{_, y}, _} -> y end)
    |> Enum.sort_by(fn {y, _} -> y end)
    |> Enum.map(row_fun)
  end

  @impl GenServer
  def handle_info({:game, _game_id, statuses, metadata}, state) do
    ExNcurses.clear()
    ExNcurses.mvaddstr(0, 1, "Duration: #{metadata[:duration]}ms")
    ExNcurses.wclear(state.window)
    ExNcurses.wborder(state.window)

    Enum.each(Enum.with_index(format_game(statuses)), fn {flags, y} ->
      Enum.each(Enum.with_index(flags), fn {flag, x} ->
        if flag do
          ExNcurses.wmove(state.window, 1 + y, 1 + x * 2)
          ExNcurses.waddstr(state.window, "*")
        end
      end)
    end)

    ExNcurses.refresh()
    ExNcurses.wrefresh(state.window)
    {:noreply, state}
  end

  def handle_info({:ex_ncurses, :key, _}, state) do
    {:stop, :normal, stop(state)}
  end

  defp init_dimensions do
    with {:ok, width} <- :io.columns(),
         {:ok, height} <- :io.rows() do
      window_width = width - 4
      window_height = height - 4
      window_dimensions = %{width: window_width, height: window_height, top: 1, left: 1}
      game_width = ceil(window_width / 2)
      game_height = window_height
      game_dimensions = %{width: game_width, height: game_height}

      cond do
        game_width < 5 -> {:error, :insufficient_width}
        game_height < 5 -> {:error, :insufficient_height}
        true -> {:ok, window_dimensions, game_dimensions}
      end
    end
  end

  defp init_ncurses(%{width: width, height: height, top: top, left: left}) do
    :ok = ExNcurses.initscr()
    :ok = ExNcurses.listen()
    :ok = ExNcurses.noecho()
    window = ExNcurses.newwin(height + 2, width + 2, top, left)
    {:ok, window}
  end

  defp init_game(%{width: width, height: height}) do
    {:ok, pid} = Life.create(width, height)
    :ok = GenServer.call(pid, :subscribe)
    :ok = GenServer.call(pid, :start)
    {:ok, pid}
  end

  defp stop(state) do
    :ok = ExNcurses.stop_listening()
    :ok = ExNcurses.delwin(state.window)
    :ok = ExNcurses.flushinp()
    :ok = ExNcurses.curs_set(1)
    :ok = ExNcurses.endwin()
    :ok = GenServer.stop(state.pid)
    {:ok, %{state | pid: nil, window: nil}}
  end
end
