# SPDX-License-Identifier: MIT
# Copyright (c) 2026 K. S. Ernest (iFire) Lee
defmodule Uro.Installer do
  @moduledoc """
  The node's installer: fetches FoundationDB by pinned hash into a node-local directory,
  starts fdbserver under OTP supervision, configures it once and reports `status minimal`.
  It needs no database and no other node; its state is the files under `dir`.
  """

  # No FoundationDB 8 release asset is published yet; 7.3.79-weftspun-dev.6 is the newest
  # hash-pinned build of the fork.
  @release "https://github.com/V-Sekai-fire/datasource-foundationdb/releases/download/7.3.79-weftspun-dev.6"

  @platforms %{
    {:unix, :linux, "x86_64"} => %{
      "fdbserver" =>
        {"#{@release}/fdbserver.linux.x86_64",
         "f4abb1162469158c366114f3b842b6dd3fa679b0389b2c0a80e1a8d73ad90914"},
      "fdbcli" =>
        {"#{@release}/fdbcli.linux.x86_64",
         "978bf1eeedb7f4077623ce20ca57cdd206ab5ad031c00c6f67a35ce3342f9b1d"}
    }
  }

  def assets do
    {family, name} = :os.type()

    architecture =
      :erlang.system_info(:system_architecture) |> to_string() |> String.split("-") |> hd()

    case Map.fetch(@platforms, {family, name, architecture}) do
      {:ok, assets} -> {:ok, assets}
      :error -> {:error, "no pinned FoundationDB build for #{family}/#{name}/#{architecture}"}
    end
  end

  def binary(dir, name), do: Path.join([dir, "bin", name])
  def cluster_file(dir), do: Path.join(dir, "fdb.cluster")

  def install(dir, port, supervisor, assets) do
    with :ok <- fetch_all(dir, assets),
         :ok <- write_layout(dir, port),
         {:ok, _pid} <- start_server(dir, port, supervisor),
         :ok <- configure_once(dir) do
      wait_available(dir, 60)
    end
  end

  defp fetch_all(dir, assets) do
    Enum.reduce_while(assets, :ok, fn {name, {url, sha256}}, :ok ->
      case fetch(binary(dir, name), url, sha256) do
        :ok -> {:cont, :ok}
        error -> {:halt, error}
      end
    end)
  end

  defp fetch(path, url, sha256) do
    File.mkdir_p!(Path.dirname(path))

    with :ok <- if(File.exists?(path), do: :ok, else: download(url, path)) do
      case file_sha256(path) do
        ^sha256 ->
          File.chmod!(path, 0o755)

        actual ->
          File.rm(path)

          {:error,
           "sha256 mismatch for #{Path.basename(path)}: expected #{sha256}, got #{actual}; refused"}
      end
    end
  end

  defp download(url, path) do
    {:ok, _} = Application.ensure_all_started([:inets, :ssl])
    partial = path <> ".part"

    ssl = [
      verify: :verify_peer,
      cacerts: :public_key.cacerts_get(),
      customize_hostname_check: [match_fun: :public_key.pkix_verify_hostname_match_fun(:https)]
    ]

    case :httpc.request(:get, {String.to_charlist(url), []}, [ssl: ssl, autoredirect: true],
           stream: String.to_charlist(partial)
         ) do
      {:ok, :saved_to_file} -> File.rename(partial, path)
      other -> {:error, "download of #{url} failed: #{inspect(other)}"}
    end
  end

  defp file_sha256(path) do
    path
    |> File.stream!(1_048_576)
    |> Enum.reduce(:crypto.hash_init(:sha256), &:crypto.hash_update(&2, &1))
    |> :crypto.hash_final()
    |> Base.encode16(case: :lower)
  end

  defp write_layout(dir, port) do
    File.mkdir_p!(Path.join(dir, "data"))
    File.mkdir_p!(Path.join(dir, "logs"))
    path = cluster_file(dir)
    unless File.exists?(path), do: File.write!(path, "installer:node@127.0.0.1:#{port}\n")
    :ok
  end

  defp start_server(dir, port, supervisor) do
    case DynamicSupervisor.start_child(supervisor, {Uro.Installer.Fdbserver, {dir, port}}) do
      {:error, {:already_started, pid}} -> {:ok, pid}
      result -> result
    end
  end

  # A marker file keeps `configure new` to the first run; a second one would be refused anyway.
  defp configure_once(dir) do
    marker = Path.join(dir, "configured")

    if File.exists?(marker) do
      :ok
    else
      Enum.reduce_while(1..30, {:error, "configure new single memory did not succeed"}, fn _,
                                                                                           last ->
        {output, _} = fdbcli(dir, "configure new single memory")

        if output =~ "Database created" or output =~ "already exists" do
          File.write!(marker, output)
          {:halt, :ok}
        else
          Process.sleep(1_000)
          {:cont, put_elem(last, 1, "configure new single memory: " <> output)}
        end
      end)
    end
  end

  defp wait_available(dir, tries) do
    case status(dir) do
      {:ok, _} = available ->
        available

      error when tries <= 1 ->
        error

      _ ->
        Process.sleep(1_000)
        wait_available(dir, tries - 1)
    end
  end

  def status(dir) do
    case File.exists?(binary(dir, "fdbcli")) do
      false ->
        {:error, "FoundationDB is not installed: no fdbcli at #{binary(dir, "fdbcli")}"}

      true ->
        {output, _} = fdbcli(dir, "status minimal")

        case output =~ "The database is available." do
          true -> {:ok, String.trim(output)}
          false -> {:error, String.trim(output)}
        end
    end
  end

  defp fdbcli(dir, command) do
    System.cmd(
      binary(dir, "fdbcli"),
      ["-C", cluster_file(dir), "--exec", command, "--timeout", "5"],
      stderr_to_stdout: true
    )
  end
end
