defmodule Life.Helpers do
  def async_each(enum, task_fun, options \\ []) do
    async_stream(enum, task_fun, options)
    |> Stream.run()
  end

  def async_map(enum, task_fun, options \\ []) do
    async_stream(enum, task_fun, options)
    |> Enum.to_list()
  end

  def async_stream(enum, task_fun, options \\ []) do
    max_concurrency = Keyword.get_lazy(options, :max_concurrency, &get_max_concurrency/0)
    timeout = Keyword.get(options, :timeout, :infinity)
    options = [max_concurrency: max_concurrency, timeout: timeout]
    Task.async_stream(enum, task_fun, options)
  end

  defp get_max_concurrency do
    System.schedulers_online() * 8
  end
end
