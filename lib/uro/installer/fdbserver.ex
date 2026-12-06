# SPDX-License-Identifier: MIT
# Copyright (c) 2026 K. S. Ernest (iFire) Lee
defmodule Uro.Installer.Fdbserver do
  @moduledoc "Owns one fdbserver OS process through a Port; its supervisor restarts it when it exits."
  use GenServer, restart: :permanent

  def start_link({dir, port}), do: GenServer.start_link(__MODULE__, {dir, port}, name: __MODULE__)

  def os_pid, do: GenServer.call(__MODULE__, :os_pid)

  @impl true
  def init({dir, port}) do
    Process.flag(:trap_exit, true)

    server =
      Port.open({:spawn_executable, Uro.Installer.binary(dir, "fdbserver")}, [
        :binary,
        :exit_status,
        :stderr_to_stdout,
        args: [
          "-p",
          "127.0.0.1:#{port}",
          "-C",
          Uro.Installer.cluster_file(dir),
          "-d",
          Path.join(dir, "data"),
          "-L",
          Path.join(dir, "logs")
        ]
      ])

    {:os_pid, os_pid} = Port.info(server, :os_pid)
    {:ok, %{port: server, os_pid: os_pid}}
  end

  @impl true
  def handle_call(:os_pid, _from, state), do: {:reply, state.os_pid, state}

  @impl true
  def handle_info({port, {:exit_status, status}}, %{port: port} = state),
    do: {:stop, {:fdbserver_exited, status}, %{state | os_pid: nil}}

  def handle_info({port, {:data, _}}, %{port: port} = state), do: {:noreply, state}
  def handle_info({:EXIT, _, _}, state), do: {:noreply, state}

  # Closing a Port does not end the OS process; fdbserver does not read stdin.
  @impl true
  def terminate(_reason, %{os_pid: nil}), do: :ok
  def terminate(_reason, %{os_pid: os_pid}), do: System.cmd("kill", ["-TERM", "#{os_pid}"])
end
