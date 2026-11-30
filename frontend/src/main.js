import { createApp } from 'vue'
import { createPinia } from 'pinia'

import App from './App.vue'
import router from './router'
import * as ElementPlusIconsVue from '@element-plus/icons-vue'
import 'element-plus/dist/index.css'
// 全局主题（纸金）：token 定义 + 安全 reset，规范见 docs/design/theme.md。
// 必须在 Element Plus 之后引入，让滚动条/选区/底色收敛到统一主题。
import './styles/global.scss'

const app = createApp(App)

app.use(createPinia())
app.use(router)
for (const [key, component] of Object.entries(ElementPlusIconsVue)) {
  app.component(key, component)
}


app.mount('#app')
