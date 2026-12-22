import { createApp } from 'vue'
import { createPinia } from 'pinia'

import App from './App.vue'
import router from './router'
// 全局主题（纸金）：token 定义 + 安全 reset，规范见 docs/design/theme.md。
// Element Plus 样式不在这里全局引入：只在管理台 / 拾光页按需加载，公开页面保持轻量。
import './styles/global.scss'

const app = createApp(App)

app.use(createPinia())
app.use(router)

app.mount('#app')
