// defineConfig 从 vitest/config 引：同一份配置里要写 test 块（vite 的类型不认识它）
import { defineConfig } from 'vitest/config'
import react from '@vitejs/plugin-react'

const isIOSBuild = process.env.INSECT_IOS_BUILD === '1'

export default defineConfig({
  // iOS 将产物作为本地文件装进 App，必须使用相对资源路径；线上仍使用根路径。
  base: isIOSBuild ? './' : '/',
  plugins: [
    react(),
    ...(isIOSBuild
      ? [{
          name: 'ios-offline-html',
          transformIndexHtml(html: string) {
            // iOS 版必须真正离线：使用系统字体，也不加载网页端统计脚本。
            return html
              .replace(/\s*<link rel="preconnect" href="https:\/\/fonts\.(?:googleapis|gstatic)\.com"(?: crossorigin)? \/>/g, '')
              .replace(/\s*<link\s+href="https:\/\/fonts\.googleapis\.com[\s\S]*?\/>/g, '')
              .replace(/\s*<noscript>[\s\S]*?fonts\.googleapis\.com[\s\S]*?<\/noscript>/g, '')
              .replace(/\s*<script\s+defer\s+src="https:\/\/analytics\.fojin\.app\/script\.js"[\s\S]*?<\/script>/g, '')
          },
        }]
      : []),
  ],
  server: { port: 5178, host: true },
  build: {
    rollupOptions: {
      // preview.html 是模型调试台，与主站一起构建以免它悄悄失效
      input: { main: 'index.html', en: 'en/index.html', preview: 'preview.html' },
    },
  },
  test: {
    // 只收 src/ 下的测试。vitest 默认 glob 整个仓库的 *.test.*，而并行 agent 的
    // git worktree 挂在 .claude/worktrees/ 下、各带一整份 src 副本 —— 默认规则会把
    // 几份测试套件一起吞进来（实测 236 文件），相对 cwd 读文件的测试
    // （no-hardcoded-cjk 等）随即大面积串扰误报。
    include: ['src/**/*.{test,spec}.{ts,tsx}'],
    environmentOptions: {
      jsdom: {
        // Storage 只有在非 opaque origin 下可用；让浏览器语义与线上站点一致。
        url: 'https://insect-world.xinghebit.com/',
      },
    },
  },
})
