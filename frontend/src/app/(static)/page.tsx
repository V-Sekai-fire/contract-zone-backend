import { LobbyClient } from "./lobby-client";

import type { Metadata } from "next";

export const metadata: Metadata = { title: "V-Sekai Lobby" };

// Static shell; the live, per-poll server list hydrates client-side in LobbyClient.
export default function LobbyPage() {
	return <LobbyClient />;
}
