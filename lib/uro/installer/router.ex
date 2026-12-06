# SPDX-License-Identifier: MIT
# Copyright (c) 2026 K. S. Ernest (iFire) Lee
defmodule Uro.Installer.Router do
  @moduledoc "The installer's own website: `/setup`. No session, no Repo, no Uro.Endpoint."
  use Plug.Router

  plug(:match)
  plug(:dispatch)

  get "/setup" do
    page(conn, Uro.Installer.status(dir()))
  end

  post "/setup" do
    result =
      case Uro.Installer.assets() do
        {:ok, assets} ->
          Uro.Installer.install(dir(), fdb_port(), Uro.Installer.Processes, assets)

        error ->
          error
      end

    page(conn, result)
  end

  match _ do
    conn |> put_resp_header("location", "/setup") |> send_resp(302, "")
  end

  defp dir, do: Application.fetch_env!(:uro, :installer_dir)
  defp fdb_port, do: Application.fetch_env!(:uro, :installer_fdb_port)

  defp page(conn, result) do
    {heading, text} =
      case result do
        {:ok, output} -> {"FoundationDB is running", output}
        {:error, reason} when is_binary(reason) -> {"FoundationDB is not running", reason}
        {:error, reason} -> {"FoundationDB is not running", inspect(reason)}
      end

    body = """
    <!DOCTYPE html>
    <html><head><meta charset="utf-8"><title>Node setup</title></head>
    <body>
    <h1>Node setup</h1>
    <h2>#{heading}</h2>
    <pre id="status">#{Plug.HTML.html_escape(text)}</pre>
    <form method="post" action="/setup"><button type="submit">Install FoundationDB</button></form>
    </body></html>
    """

    conn |> put_resp_content_type("text/html") |> send_resp(200, body)
  end
end
