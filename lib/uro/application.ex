# SPDX-License-Identifier: MIT
# Copyright (c) 2026 K. S. Ernest (iFire) Lee
defmodule Uro.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  def start(_type, _args) do
    # Attach OpenTelemetry instrumentation to Phoenix + Ecto. Span exporting
    # is configured via :opentelemetry / :opentelemetry_exporter in
    # config/prod.exs.
    OpentelemetryPhoenix.setup(adapter: :bandit)
    OpentelemetryEcto.setup([:uro, :repo])

    children =
      case {System.get_env("URO_MODE"), System.get_env("MINIMAL_START")} do
        {"installer", _} -> installer_children()
        {_, "true"} -> []
        _ -> uro_children()
      end

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: Uro.Supervisor]
    Supervisor.start_link(Enum.reject(children, &is_nil/1), opts)
  end

  # The installer must run before FoundationDB exists, so it starts none of Uro's tree.
  defp installer_children do
    [
      {DynamicSupervisor, name: Uro.Installer.Processes, strategy: :one_for_one},
      {Bandit, plug: Uro.Installer.Router, port: Application.fetch_env!(:uro, :installer_port)}
    ]
  end

  defp uro_children do
    [
      Uro.Repo,
      Uro.Endpoint,
      Uro.VSekai.ZoneJanitor,
      Uro.AgentTasks.Janitor,
      lobby_poller(),
      Uro.Pow.DetsCache,
      {Phoenix.PubSub, [name: Uro.PubSub, adapter: Phoenix.PubSub.PG2]},
      Uro.Zones.Slots,
      Uro.Zones.PairKeys,
      ExMarcel.TableWrapper,

      # ExMarcel
      {Task, fn -> Uro.Helpers.Validation.init_extra_extensions() end}
    ]
  end

  defp lobby_poller do
    if Application.get_env(:uro, :lobby_poller, true), do: Uro.Lobby.Poller
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  def config_change(changed, _new, removed) do
    Uro.Endpoint.config_change(changed, removed)
    :ok
  end
end
