import tailwindcss from '@tailwindcss/vite';
import adapter from '@sveltejs/adapter-static';
import { sveltekit } from '@sveltejs/kit/vite';
import { defineConfig, loadEnv } from 'vite';

export default defineConfig(({ mode }) => {
	const env = loadEnv(mode, process.cwd(), '');
	const backendTarget = env.ZAMMAD_DEV_PROXY_TARGET || 'http://127.0.0.1:8000';
	const wsTarget = backendTarget.replace(/^http/, 'ws');

	return {
		plugins: [
			tailwindcss(),
			sveltekit({
				compilerOptions: {
					// Force runes mode for the project, except for libraries. Can be removed in svelte 6.
					runes: ({ filename }) =>
						filename.split(/[/\\]/).includes('node_modules') ? undefined : true
				},
				adapter: adapter({
					fallback: 'index.html'
				}),
				csrf: {
					trustedOrigins: []
				}
			})
		],
		server: {
			proxy: {
				'/api': {
					target: backendTarget,
					changeOrigin: true
				},
				'/graphql': {
					target: backendTarget,
					changeOrigin: true
				},
				'/auth': {
					target: backendTarget,
					changeOrigin: true
				},
				'/assets': {
					target: backendTarget,
					changeOrigin: true
				},
				'/ws': {
					target: wsTarget,
					ws: true,
					changeOrigin: true
				}
			}
		}
	};
});
