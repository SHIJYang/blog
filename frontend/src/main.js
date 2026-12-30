import { createApp } from 'vue'
import { createPinia } from 'pinia'

import App from './App.vue'
import router from './router'
// 全局主题（纸金）：token 定义 + 安全 reset，规范见 docs/design/theme.md。
// 全站组件统一由 Ui* 组件系统提供，样式集中在 ui.scss。
import './styles/global.scss'
import './styles/dawn.scss'
import './styles/ui.scss'
import { installUi } from './components/ui/index.js'

const app = createApp(App)

app.use(createPinia())
app.use(router)
installUi(app)

app.mount('#app')
