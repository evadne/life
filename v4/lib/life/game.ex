defmodule Life.Game do
  @moduledoc """
  Stateless module representing an ongoing Game of Life.

  Within this particular implementation, the game is bounded with a ring of permanently dead
  cells. Other cells within the game will continue to live or die according to game rules.
  """

  alias Life.Rule

  defmodule State do
    defstruct width: nil, height: nil, cells: []
  end

  def build(width, height) when width > 3 and height > 3 do
    %State{width: width, height: height, cells: build_cells(width, height)}
  end

  def iterate(state) do
    %{state | cells: iterate_cells(state.cells, state.width, state.height)}
  end

  defp iterate_cells(cells, width, height) do
    map_fun = fn {{x, y}, _} ->
      cond do
        is_border(x, y, width, height) -> {{x, y}, false}
        true -> iterate_cell(x, y, cells)
      end
    end

    Enum.map(cells, map_fun)
    |> Enum.into(%{})

    # import Life.Helpers
    #
    # async_stream(cells, map_fun)
    # |> Stream.map(fn {:ok, value} -> value end)
    # |> Enum.to_list()
    # |> Enum.into(%{})
  end

  defp iterate_cell_enumerate(x, y, cells) do
    for dx <- [-1, 0, 1], dy <- [-1, 0, 1] do
      Map.get(cells, {x + dx, y + dy})
    end
  end

  defp iterate_cell(x, y, cells) do
    result = Rule.compute(iterate_cell_enumerate(x, y, cells))
    {{x, y}, result}
  end

  defp build_cells(width, height) do
    for x <- 0..(width - 1), y <- 0..(height - 1), into: %{} do
      build_cell(x, y, width, height)
    end
  end

  defp build_cell(x, y, width, height) do
    cond do
      is_border(x, y, width, height) -> {{x, y}, false}
      # true -> {{x, y}, Enum.random([true, false])}
      SimplexNoiseImproved.noise(x, y) > -0.05 -> {{x, y}, true}
      true -> {{x, y}, false}
    end
  end

  @compile {:inline, is_border: 4}
  defp is_border(x, y, w, h)
  defp is_border(0, _, _, _), do: true
  defp is_border(_, 0, _, _), do: true
  defp is_border(x, _, w, _) when x + 1 == w, do: true
  defp is_border(_, y, _, h) when y + 1 == h, do: true
  defp is_border(_, _, _, _), do: false
end
