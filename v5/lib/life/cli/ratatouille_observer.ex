defmodule Life.CLI.RatatouilleObserver do
  @behaviour Ratatouille.App
  @interval 1000 / 50

  def start do
    Ratatouille.run(__MODULE__, interval: 1)
  end

  defmodule State do
    @type t :: %__MODULE__{
            status: :running | :paused,
            error: term(),
            overlay: true | false,
            pid: pid(),
            board: [{non_neg_integer(), non_neg_integer()}] | nil,
            board_size: {non_neg_integer(), non_neg_integer()},
            canvas_size: {non_neg_integer(), non_neg_integer()},
            cell_size: {non_neg_integer(), non_neg_integer()},
            duration: non_neg_integer() | nil
          }

    defstruct status: :running,
              error: nil,
              overlay: false,
              pid: nil,
              board: nil,
              board_size: nil,
              canvas_size: nil,
              cell_size: nil,
              duration: nil
  end

  @impl Ratatouille.App
  def init(%{window: window}) do
    init_all(window.width, window.height)
  end

  @impl Ratatouille.App
  def update(%{status: :paused} = state, {:event, %{key: ?\s}}), do: %{state | status: :running}
  def update(%{status: :paused} = state, :tick), do: state
  def update(%{status: :paused} = state, {:event, %{ch: ?n}}), do: update_game_tick(state)
  def update(%{status: :running} = state, {:event, %{key: ?\s}}), do: %{state | status: :paused}
  def update(%{status: :running} = state, :tick), do: update_game_tick(state)
  def update(%{status: :running} = state, {:event, %{ch: ?n}}), do: state
  def update(state, {:event, %{ch: ?r}}), do: update_game_reset(state)
  def update(state, {:event, %{key: _}}), do: %{state | overlay: !state.overlay}
  def update(state, {:resize, %{w: w, h: h}}), do: update_game_resize(w, h, state)

  @impl Ratatouille.App
  def render(%{error: reason} = state) when not is_nil(reason), do: render_error(state)
  def render(%{board: nil} = state), do: render_empty(state)
  def render(state), do: render_game(state)

  @impl Ratatouille.App
  def subscribe(_state) do
    Ratatouille.Runtime.Subscription.interval(@interval, :tick)
  end

  defp init_all(window_width, window_height) do
    {:ok, board_size, canvas_size, cell_size} = init_dimensions(window_width, window_height)
    {board_width, board_height} = board_size
    {:ok, pid} = init_game(board_width, board_height)
    %State{pid: pid, board_size: board_size, canvas_size: canvas_size, cell_size: cell_size}
  end

  defp init_dimensions(window_width, window_height) do
    cell_width = 2
    cell_height = 1
    board_width = floor((window_width - 0) / cell_width)
    board_height = floor((window_height - 1) / cell_height)
    canvas_width = board_width * cell_width
    canvas_height = board_height * cell_height

    with true <- board_width > 5, true <- board_height > 5 do
      {:ok, {board_width, board_height}, {canvas_width, canvas_height}, {cell_width, cell_height}}
    else
      _ -> {:error, :insufficient_size}
    end
  end

  defp init_game(width, height) do
    {:ok, pid} = Life.create(width, height)
    :ok = GenServer.call(pid, :subscribe)
    {:ok, pid}
  end

  defp update_game_tick(state) do
    _ = Process.send(state.pid, :tick, [])

    receive do
      {:game, _, game_cells, game_metadata} ->
        board = for {{x, y}, true} <- game_cells, do: {x, y}
        duration = Keyword.get(game_metadata, :duration)
        %{state | board: board, duration: duration}
    end
  end

  defp update_game_resize(window_width, window_height, state) do
    case init_dimensions(window_width, window_height) do
      {:ok, {board_width, board_height} = board_size, canvas_size, cell_size} ->
        state = %{state | error: nil}
        :ok = GenServer.call(state.pid, {:resize, board_width, board_height})
        %{state | board_size: board_size, canvas_size: canvas_size, cell_size: cell_size}

      {:error, reason} ->
        %{state | error: reason}
    end
  end

  defp update_game_reset(state) do
    {board_width, board_height} = state.board_size
    :ok = GenServer.call(state.pid, {:resize, board_width, board_height})
    drain_messages()
    update_game_tick(%{state | board: nil})
  end

  defp drain_messages do
    receive do
      _ -> drain_messages()
    after
      0 -> :ok
    end
  end

  defp render_error(state) do
    import Ratatouille.View

    view do
      label(content: "Error", color: :red)
      label(content: to_string(state.error))
    end
  end

  defp render_empty(_) do
    import Ratatouille.View

    view do
      # nothing
    end
  end

  defp render_game(state) do
    import Ratatouille.View
    {canvas_width, canvas_height} = state.canvas_size
    {cell_width, cell_height} = state.cell_size
    {board_width, board_height} = state.board_size

    view(top_bar: render_bar(state)) do
      canvas(width: canvas_width, height: canvas_height) do
        for {x, y} <- state.board, x < board_width, y < board_height do
          for dx <- 0..(cell_width - 1), dy <- 0..(cell_height - 1) do
            canvas_cell(x: x * cell_width + dx, y: y * cell_height + dy, char: "▓")
          end
        end
      end

      render_overlay(state)
    end
  end

  defp render_overlay(%{overlay: true}) do
    import Ratatouille.View

    overlay(padding: 10) do
      panel(height: :fill, padding: 0) do
        label(content: " Elixir Life")
        label(content: "")
        label(content: " - Press the [Space] key to pause or unpause.")
        label(content: " - Press the [R] key to reset.")
        label(content: " - Press the [N] key to advance by one step, when paused.")
        label(content: " - Press the [Q] key to exit.")
        label(content: " - Press any other key to toggle this message.")
      end
    end
  end

  defp render_overlay(_) do
    nil
  end

  defp render_colour(actual, allowed) do
    cond do
      actual < allowed * 0.9 -> :green
      actual < allowed -> :yellow
      true -> :red
    end
  end

  defp render_bar_label_left(state) do
    time_spent = state.duration
    time_allowed = floor(@interval * 1000)
    time_colour = render_colour(time_spent, time_allowed)

    with :running <- state.status do
      time_fps = :erlang.float_to_binary(1_000_000 / max(time_spent, time_allowed), decimals: 2)
      {"Duration: #{time_spent}µs / #{time_allowed}µs (#{time_fps} FPS)", time_colour}
    else
      :paused -> {"Duration: #{time_spent}µs", time_colour}
    end
  end

  defp render_bar(state) do
    import Ratatouille.View
    {canvas_width, _canvas_height} = state.canvas_size
    {board_width, board_height} = state.board_size

    {label_left, label_left_colour} = render_bar_label_left(state)
    label_right = "#{board_width} × #{board_height}"
    label_right = String.pad_leading(label_right, max(0, floor(canvas_width / 2)), " ")

    bar do
      row do
        column(size: 6) do
          label(content: label_left, color: label_left_colour, attributes: [:bold])
        end

        column(size: 6) do
          label(content: label_right)
        end
      end
    end
  end
end
