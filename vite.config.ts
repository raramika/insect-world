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
    // three 本体约 690KB（177KB gzip）且无法再拆，已经懒加载；阈值抬到它之上，
    // 告警留给真正新冒出来的大块。
    chunkSizeWarningLimit: 750,
    rolldownOptions: {
      // preview.html 是模型调试台，与主站一起构建以免它悄悄失效
      input: { main: 'index.html', en: 'en/index.html', preview: 'preview.html' },
      output: {
        // 第三方库按发版节奏分包：业务代码天天改，three/r3f/react 半年不动，
        // 拆开后发版只让访客重下业务 chunk。postprocessing 不列 —— 它只跟着
        // 懒加载的 PostFX 走，并进 vendor 反而会被提前拉下来。
        codeSplitting: {
          // 默认会把组内模块的依赖一并吸进来：r3f 组就会吞掉 react 与 three，
          // 入口为了 react 被迫预载整个 3D 栈。关掉后各组只收自己 test 命中的模块。
          includeDependenciesRecursively: false,
          groups: [
            // Vite 的懒加载辅助函数也钉在这里，否则它会落进第一个用到它的 r3f 组
            { name: 'vendor-react', test: /\/node_modules\/(react|react-dom|scheduler)\/|vite\/preload-helper/, priority: 30 },
            { name: 'vendor-three', test: /\/node_modules\/three\//, priority: 20 },
            {
              name: 'vendor-r3f',
              test: /\/node_modules\/(@react-three\/(fiber|drei)|three-stdlib|camera-controls|maath|troika-[^/]+|zustand|its-fine|suspend-react|@monogrid|meshline|stats-gl|three-mesh-bvh|@use-gesture|react-reconciler|react-use-measure|@pmndrs)\//,
              priority: 10,
            },
          ],
        },
      },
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
    setupFiles: ['./src/test-setup.ts'],
  },
})
