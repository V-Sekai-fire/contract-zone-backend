# SPDX-License-Identifier: MIT
# Copyright (c) 2026 K. S. Ernest (iFire) Lee
defmodule Uro.InstallerTest do
  use ExUnit.Case, async: false
  import Plug.Test

  @moduletag :tmp_dir

  setup %{tmp_dir: tmp_dir} do
    start_supervised!({DynamicSupervisor, name: Uro.Installer.Processes, strategy: :one_for_one})
    # INSTALLER_TEST_DIR lets CI corrupt a finished install and rerun this file as a control.
    dir = System.get_env("INSTALLER_TEST_DIR", tmp_dir)
    Application.put_env(:uro, :installer_dir, dir)
    Application.put_env(:uro, :installer_fdb_port, 4796)
    %{dir: dir, empty_dir: tmp_dir}
  end

  defp setup_page(method, dir) do
    Application.put_env(:uro, :installer_dir, dir)
    conn(method, "/setup") |> Uro.Installer.Router.call([]) |> Map.fetch!(:resp_body)
  end

  test "a wrong hash is refused and nothing is started", %{empty_dir: dir} do
    File.mkdir_p!(Path.join(dir, "bin"))
    File.write!(Uro.Installer.binary(dir, "fdbserver"), "not fdbserver")
    File.write!(Uro.Installer.binary(dir, "fdbcli"), "not fdbcli")
    {:ok, assets} = Uro.Installer.assets()

    assert {:error, "sha256 mismatch for fdb" <> _} =
             Uro.Installer.install(dir, 4796, Uro.Installer.Processes, assets)

    assert Process.whereis(Uro.Installer.Fdbserver) == nil
    refute File.exists?(Uro.Installer.cluster_file(dir))
  end

  test "an install dir with no binary shows the error, not available", %{empty_dir: dir} do
    body = setup_page(:get, Path.join(dir, "nothing-installed"))
    assert body =~ "FoundationDB is not installed"
    refute body =~ "The database is available."
  end

  @tag :installer_download
  @tag timeout: 900_000
  test "installing the pinned build reaches an available database", %{dir: dir} do
    body = setup_page(:post, dir)
    assert body =~ "The database is available.", body
  end
end
