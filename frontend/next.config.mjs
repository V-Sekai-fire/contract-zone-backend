/** @type {import('next').NextConfig} */
const nextConfig = {
	eslint: {
		ignoreDuringBuilds: true
	},
	images: {
		unoptimized: true
	},
	// Static export (no Node/Deno runtime): `next build` emits static HTML/JS to out/, served by
	// Caddy/CDN. Rewrites are unsupported under export, so the /@:username alias moves client-side.
	output: "export"
};

export default nextConfig;
