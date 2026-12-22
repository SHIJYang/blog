import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'
import vueDevTools from 'vite-plugin-vue-devtools'
import { fileURLToPath, URL } from 'node:url'
import path from 'path'

import Icons from 'unplugin-icons/vite'
import IconsResolver from 'unplugin-icons/resolver'
import AutoImport from 'unplugin-auto-import/vite'
import Components from 'unplugin-vue-components/vite'
import { ElementPlusResolver } from 'unplugin-vue-components/resolvers'
import { compression } from 'vite-plugin-compression2'

const pathSrc = path.resolve(__dirname, 'src')

export default defineConfig(({ command, mode }) => {
  // 不读 .env：前端所有配置集中在本文件与 src/utils/request.js
  // /api 代理目标固定为本机后端（后端 3000 直连 Supabase）
  const apiTarget = 'http://localhost:3000'

  const isDev = mode === 'development'
  const isBuild = command === 'build' && mode === 'production'

  return {
    plugins: [
      vue(),
      // 仅开发模式注册 Vue DevTools，不进入生产产物
      ...(isDev ? [vueDevTools()] : []),
      AutoImport({
        imports: ['vue'],
        resolvers: [
          ElementPlusResolver({ importStyle: false }),
          IconsResolver({
            prefix: 'Icon',
          }),
        ],
        dts: path.resolve(pathSrc, 'auto-imports.d.ts'),
      }),
      Components({
        resolvers: [
          IconsResolver({
            enabledCollections: ['ep'],
          }),
          // 样式由管理台 / 拾光页整包引入，这里不再逐组件注入，避免重复 CSS
          ElementPlusResolver({ importStyle: false }),
        ],
        dts: path.resolve(pathSrc, 'components.d.ts'),
      }),
      Icons({
        autoInstall: true,
      }),
      // 仅生产构建启用 gzip 预压缩，产出 .gz 供 nginx gzip_static 直接返回
      ...(isBuild
        ? [
            compression({
              algorithm: 'gzip',
              include: /\.(html|txt|css|js|mjs|json|svg)$/i,
              threshold: 10240, // 小于 10KB 的文件不预压缩
            }),
          ]
        : []),
    ],
    resolve: {
      alias: {
        '@': fileURLToPath(new URL('./src', import.meta.url))
      }
    },
    server: {
      host: '0.0.0.0',
      port: 5173,
      proxy: {
        '/api': {
          target: apiTarget,
          changeOrigin: true,
        }
        // 联调远程时把 apiTarget 改成 http://118.190.133.231:32658
      }
    },
    // npm run preview 本地验证生产构建时使用同款代理
    preview: {
      host: '0.0.0.0',
      port: 4173,
      proxy: {
        '/api': {
          target: apiTarget,
          changeOrigin: true,
        }
      }
    },
    build: {
      outDir: 'dist',  // 打包输出目录
      assetsDir: 'assets',  // 静态资源目录
      sourcemap: false,  // 生产环境不生成 sourcemap
      minify: 'terser',  // 代码压缩
      terserOptions: {
        compress: {
          drop_console: true,  // 打包时去掉 console.log
          drop_debugger: true  // 去掉 debugger
        }
      },
      // 分包后单 chunk 仍可能超过默认 500kB 警告线；aieditor 编辑器库约 1.8MB（仅写文章页按需加载），放宽到 2000
      chunkSizeWarningLimit: 2000,
      rollupOptions: {
        output: {
          // 显式分组：vue 运行时 / element-plus / aieditor 各自独立 chunk。
          // 注意 vue 组必须排在前面，避免 @vue/* 被 element-plus 的依赖递归卷进同一个包。
          codeSplitting: {
            groups: [
              {
                name: 'vue-vendor',
                test: /node_modules[\\/](vue|vue-router|pinia|@vue)[\\/]/
              },
              {
                name: 'element-plus',
                // 只收 JS 模块；dist/index.css 若被分进该组，入口会多出一条无意义的 JS 预加载
                test: /node_modules[\\/](element-plus|@element-plus|@popperjs|async-validator)[\\/].*\.m?js$/
              },
              {
                name: 'aieditor',
                test: /node_modules[\\/]aieditor[\\/]/
              }
            ]
          }
        }
      },
    },
  }
})
