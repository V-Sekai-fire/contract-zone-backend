import { ReactQueryDevtools } from "@tanstack/react-query-devtools";

import { Body, QueryProvider } from "./body";
import { LoadingIndicator } from "./loading-indicator";

import type { Metadata } from "next";

import "./globals.css";

export const metadata: Metadata = {
	description: "Your virtual reality platform, on your game engine.",
	title: "V-Sekai"
};

// Static export: no server-side session/theme prefetch and no runtime env injection (the Node server is
// gone). Session is fetched client-side (`~/hooks/session`), theme client-side (`~/hooks/theme`), and
// config is build-time `NEXT_PUBLIC_*`.
export default function RootLayout({
	children
}: Readonly<{
	children: React.ReactNode;
}>) {
	return (
		<html lang="en">
			<QueryProvider>
				<Body>
					<ReactQueryDevtools />
					<LoadingIndicator />
					{children}
				</Body>
			</QueryProvider>
		</html>
	);
}
