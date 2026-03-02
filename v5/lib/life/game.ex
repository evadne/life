defmodule Life.Game do
  @moduledoc """
  Stateless module representing an ongoing Game of Life.

  Within this particular implementation, the game is bounded with a ring of permanently dead
  cells. Other cells within the game will continue to live or die according to game rules.
  """

  alias Life.Rule

  defmodule State do
    defstruct width: nil, height: nil, cells: [], changed_indices: nil
  end

  def build(width, height) when width > 3 and height > 3 do
    %State{width: width, height: height, cells: build_cells(width, height)}
  end

  def iterate(%{changed_indices: nil} = state) do
    %{cells: cells, width: width, height: height} = state
    cells = iterate_cells(cells, width, height)
    changed_indices = for {{x, y}, _} <- cells, !is_border(x, y, width, height), do: {x, y}
    %{state | cells: cells, changed_indices: changed_indices}
  end

  def iterate(state) do
    %{cells: cells, changed_indices: changed_indices, width: width, height: height} = state
    iterated_indices = iterate_inspected_indices(width, height, changed_indices)
    changed_cells = iterate_changed_cells(iterated_indices, cells)
    changed_indices = for {{x, y}, _} <- changed_cells, do: {x, y}
    cells = iterate_updated_cells(cells, changed_cells)
    # true = (cells == iterate_cells(state.cells, width, height))
    %{state | cells: cells, changed_indices: changed_indices}
  end

  defp iterate_inspected_indices(width, height, indices) do
    for {x, y} <- indices,
        dx <- [-1, 0, 1],
        dy <- [-1, 0, 1],
        x = x + dx,
        y = y + dy,
        !is_border(x, y, width, height),
        reduce: MapSet.new() do
      acc -> MapSet.put(acc, {x, y})
    end
  end

  defp iterate_changed_cells(indices, cells) do
    Enum.reduce(indices, [], fn {x, y}, acc ->
      from = Map.get(cells, {x, y})
      to = iterate_cell(x, y, cells)

      cond do
        from == to -> acc
        true -> [{{x, y}, to} | acc]
      end
    end)
  end

  defp iterate_updated_cells(cells, changed_cells) do
    Enum.reduce(changed_cells, cells, fn {{x, y}, v}, cells ->
      Map.put(cells, {x, y}, v)
    end)
  end

  defp iterate_cells(cells, width, height) do
    for {{x, y}, _} <- cells, into: %{} do
      cond do
        is_border(x, y, width, height) -> {{x, y}, false}
        true -> {{x, y}, iterate_cell(x, y, cells)}
      end
    end
  end

  defp iterate_cell(x, y, cells) do
    Rule.compute(iterate_cell_enumerate(x, y, cells))
  end

  defp iterate_cell_enumerate(x, y, cells) do
    for dx <- [-1, 0, 1], dy <- [-1, 0, 1] do
      Map.get(cells, {x + dx, y + dy})
    end
  end

  defp build_cells(width, height) do
    for x <- 0..(width - 1), y <- 0..(height - 1), into: %{} do
      build_cell(x, y, width, height)
    end
  end

  defp build_cell(x, y, width, height) do
    cond do
      is_border(x, y, width, height) -> {{x, y}, false}
      true -> {{x, y}, Enum.random([true, false])}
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
