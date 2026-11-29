import { defineConfig, loadEnv } from 'vite'
import react from '@vitejs/plugin-react'

// https://vitejs.dev/config/
export default defineConfig(({ mode }) => {
  const env = loadEnv(mode, process.cwd(), '')
  return {
    plugins: [react()],
    // on EC2 the admin panel is served from https://<domain>/admin/, so it is built with VITE_BASE_PATH=/admin/
    // locally (npm run dev) it stays at /
    base: env.VITE_BASE_PATH || '/',
    server: {port : 5174}
  }
})
