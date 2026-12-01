"use client";

import { defaultTheme, themes, type Theme } from "./common";

const KEY = "theme";

// Static export: theme persists client-side in localStorage (was an httpOnly cookie on the Node server).
export function getTheme(): Theme {
	if (typeof window === "undefined") return defaultTheme;
	try {
		const theme = window.localStorage.getItem(KEY) as Theme | null;
		return theme && themes.includes(theme) ? theme : defaultTheme;
	} catch {
		return defaultTheme;
	}
}

export async function setTheme(theme: Theme) {
	if (!themes.includes(theme)) return;
	try {
		window.localStorage.setItem(KEY, theme);
	} catch {
		// private mode / blocked storage — the optimistic cache update still applies for the session
	}
}
