defmodule Life.Rule.Builder do
  @moduledoc false

  defmacro __using__(_) do
    quote do
      @before_compile unquote(__MODULE__)
    end
  end

  @doc false
  defmacro __before_compile__(_env) do
    [build_quoted_spec(), build_quoted_header()] ++ build_quoted_permutations()
  end

  defp build_quoted_spec do
    quote do
      @spec compute(nonempty_list(true | false)) :: true | false
    end
  end

  defp build_quoted_header do
    quote do
      @doc """
      Computes the cell’s desired status, given the nine cells surrounding it. The centre cell
      is the fifth element in the list and the other 8 neighbours are interchangeable but
      internally generated following the pattern with the top left corner as origin, with X and Y
      values increasing to the right and and bottom, as per convention in a flipped coordinate
      system.
      """

      def compute(list)
    end
  end

  defp build_quoted_permutations do
    for flags <- build_permutations(9) do
      quote do
        def compute(unquote(flags)) do
          unquote(compute(flags))
        end
      end
    end
  end

  defp build_permutations(power) do
    Enum.reduce(1..power, [[]], fn _, acc ->
      Enum.flat_map(acc, &[[true | &1], [false | &1]])
    end)
  end

  defp compute([nw, n, ne, w, c, e, sw, s, se]) do
    case {c, count_true([nw, n, ne, w, e, sw, s, se])} do
      {true, 2} -> true
      {true, 3} -> true
      {true, _} -> false
      {false, 3} -> true
      {false, _} -> false
    end
  end

  defp count_true(list) do
    for true <- list, reduce: 0 do
      acc -> acc + 1
    end
  end
end
