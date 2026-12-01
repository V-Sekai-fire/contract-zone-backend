import { unknownBannerState, type BannerState } from ".";

// Static export: banner-close state lives client-side in localStorage (was an httpOnly cookie on the
// Node server). At build/SSR (no window) it returns the default, so banners show until the client reads.
export function getBannerState(id?: string): BannerState {
	if (!id) return unknownBannerState;
	if (typeof window === "undefined") return { ...unknownBannerState, id };

	try {
		const raw = window.localStorage.getItem(`banner-${id}`);
		return {
			...((raw ? JSON.parse(raw) : unknownBannerState) as BannerState),
			id
		};
	} catch {
		return { ...unknownBannerState, id };
	}
}
