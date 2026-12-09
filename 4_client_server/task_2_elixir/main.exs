defmodule Drift do
  def integer(text, low, high) do
    case Integer.parse(text) do
      {n, ""} when n >= low and n <= high -> n
      _ -> raise ArgumentError, "invalid integer"
    end
  end

  def main(["server", p, w, r, t]) do
    port = integer(p, 1, 65535)
    config = {integer(w, 1, 1000), integer(r, -1_000_000, 1_000_000), integer(t, 0, 1_000_000)}
    {:ok, listener} = :gen_tcp.listen(port, [:binary, packet: :line, active: false, reuseaddr: true, packet_size: 16384])
    accept(listener, config)
  end

  def main(["client", host, p]) do
    {:ok, socket} = :gen_tcp.connect(String.to_charlist(host), integer(p, 1, 65535), [:binary, packet: :line, active: false])
    try do
      client(socket)
    after
      :gen_tcp.close(socket)
    end
  end

  def main(_), do: raise(ArgumentError, "Usage: elixir main.exs server PORT WINDOW REFERENCE TOLERANCE | client HOST PORT")

  defp accept(listener, config) do
    {:ok, socket} = :gen_tcp.accept(listener)
    pid = spawn(fn ->
      receive do
        {:start, socket} ->
          try do
            serve(socket, config, {:queue.new(), 0, 0})
          after
            :gen_tcp.close(socket)
          end
      end
    end)
    :ok = :gen_tcp.controlling_process(socket, pid)
    send(pid, {:start, socket})
    accept(listener, config)
  end

  defp serve(socket, config, state) do
    case :gen_tcp.recv(socket, 0) do
      {:ok, line} ->
        command = line |> String.trim_trailing("\n") |> String.trim_trailing("\r")
        {reply, next} = request(command, config, state)
        case :gen_tcp.send(socket, reply <> "\n") do
          :ok -> if reply != "BYE", do: serve(socket, config, next)
          _ -> :ok
        end
      _ -> :ok
    end
  end

  def request("QUIT", _, state), do: {"BYE", state}
  def request("RESET", _, _), do: {"OK", {:queue.new(), 0, 0}}
  def request("VALUE " <> text, {window, reference, tolerance}, {queue, sum, count} = state) do
    value = try do integer(text, -1_000_000, 1_000_000) rescue ArgumentError -> nil end
    if value == nil do
      {"ERR", state}
    else
      {queue, sum, count} = if count == window do
        {{:value, oldest}, rest} = :queue.out(queue)
        {rest, sum - oldest, count - 1}
      else
        {queue, sum, count}
      end
      next = {:queue.in(value, queue), sum + value, count + 1}
      {_, total, collected} = next
      reply = if collected < window do
        "WAIT #{collected}"
      else
        status = if abs(total - window * reference) > window * tolerance, do: "ALARM", else: "NORMAL"
        mean = :erlang.float_to_binary(total / window, decimals: 6)
        "#{status} #{mean}"
      end
      {reply, next}
    end
  end
  def request(_, _, state), do: {"ERR", state}

  defp client(socket) do
    case IO.gets("") do
      :eof -> :ok
      {:error, reason} -> raise inspect(reason)
      line ->
        line = if String.ends_with?(line, "\n"), do: line, else: line <> "\n"
        :ok = :gen_tcp.send(socket, line)
        case :gen_tcp.recv(socket, 0) do
          {:ok, reply} -> IO.write(reply); if reply != "BYE\n", do: client(socket)
          _ -> :ok
        end
    end
  end
end

try do
  Drift.main(System.argv())
rescue
  e -> IO.puts(:stderr, Exception.message(e)); System.halt(1)
end
