<template>
  <el-container class="admin-layout">
    <!-- 侧边栏导航 -->
    <el-aside :width="narrow ? '64px' : '212px'" class="layout-aside" :class="{ 'is-narrow': narrow }">
      <router-link to="/" class="sidebar-logo" title="回到前台">
        <span class="sidebar-logo__name">{{ narrow ? siteName.slice(0, 1) : siteName }}</span>
        <span v-if="!narrow" class="sidebar-logo__sub">管理后台</span>
      </router-link>

      <el-menu :default-active="activeMenu" class="sidebar-menu" router :collapse="narrow">
        <template v-for="item in visibleMenus" :key="item.index">
          <!-- 带子项的分组（工具） -->
          <el-sub-menu v-if="item.children" :index="item.index">
            <template #title>
              <el-icon><component :is="item.icon" /></el-icon>
              <span>{{ item.label }}</span>
            </template>
            <el-menu-item v-for="child in item.children" :key="child.index" :index="child.index">
              {{ child.label }}
            </el-menu-item>
          </el-sub-menu>

          <el-menu-item v-else :index="item.index">
            <el-icon><component :is="item.icon" /></el-icon>
            <template #title>
              <span>{{ item.label }}</span>
            </template>
          </el-menu-item>
        </template>
      </el-menu>
    </el-aside>

    <el-container class="main-container">
      <!-- 顶栏：当前页 + 当前账号 -->
      <el-header class="layout-header" height="60px">
        <div class="header-left">
          <span class="header-title">{{ currentTitle }}</span>
        </div>

        <div class="header-right">
          <router-link to="/" class="header-front-link">查看前台</router-link>

          <el-dropdown trigger="click" @command="handleCommand">
            <span class="user-dropdown-link">
              <el-avatar :size="28" :src="authStore.userInfo?.avatar || undefined" class="header-avatar">
                {{ avatarText }}
              </el-avatar>
              <span v-if="!narrow" class="header-nickname">{{ authStore.displayName || '未登录' }}</span>
              <span v-if="!narrow && authStore.role" class="header-role">{{ roleLabel }}</span>
              <el-icon class="header-arrow"><ArrowDown /></el-icon>
            </span>
            <template #dropdown>
              <el-dropdown-menu>
                <el-dropdown-item command="profile">个人中心</el-dropdown-item>
                <el-dropdown-item command="logout" divided>退出登录</el-dropdown-item>
              </el-dropdown-menu>
            </template>
          </el-dropdown>
        </div>
      </el-header>

      <!-- 主要内容渲染区 -->
      <el-main class="layout-main">
        <router-view />
      </el-main>
    </el-container>
  </el-container>
</template>

<script setup>
import { computed, onMounted, onUnmounted, ref } from 'vue'
import { useRouter, useRoute } from 'vue-router'
import { ElMessageBox, ElMessage } from 'element-plus'
import 'element-plus/dist/index.css'
import { useAuthStore } from '@/stores/auth'
import { useConfigStore } from '@/stores/config'
import {
  User,
  Document,
  Collection,
  PriceTag,
  ChatDotRound,
  Link,
  Tools,
  Setting,
  Memo,
  Platform,
  MagicStick,
  ArrowDown
} from '@element-plus/icons-vue'

const router = useRouter()
const route = useRoute()
const authStore = useAuthStore()
const configStore = useConfigStore()

const siteName = computed(() => configStore.configData?.blogname || '蒜泡水')

// 窄屏折叠侧栏
const narrow = ref(false)
function onResize() {
  narrow.value = window.innerWidth < 960
}
onMounted(() => {
  onResize()
  window.addEventListener('resize', onResize)
  // 刷新页面后 store 是空的，补拉一次当前用户（失败不阻塞，401 由拦截器统一处理）
  if (authStore.token && !authStore.userInfo) {
    authStore.fetchMe().catch(() => {})
  }
})
onUnmounted(() => {
  window.removeEventListener('resize', onResize)
})

/**
 * 菜单与角色矩阵：与后端接口的 @PreAuthorize / requireRoles 一一对应。
 * 前端隐藏只是体验，真正的拦截仍在服务端（改前端也拿不到数据）。
 *   ADMIN  —— 全部
 *   AUTHOR —— 文章 / 分类 / 标签（只管自己的内容）
 *   READER —— 不进后台
 */
const MENUS = [
  { index: '/admin/articles', label: '文章管理', icon: Document, roles: ['ADMIN', 'AUTHOR'] },
  { index: '/admin/categories', label: '分类管理', icon: Collection, roles: ['ADMIN', 'AUTHOR'] },
  { index: '/admin/tags', label: '标签管理', icon: PriceTag, roles: ['ADMIN', 'AUTHOR'] },
  { index: '/admin/comments', label: '评论管理', icon: ChatDotRound, roles: ['ADMIN'] },
  { index: '/admin/links', label: '友链管理', icon: Link, roles: ['ADMIN'] },
  { index: '/admin/users', label: '用户管理', icon: User, roles: ['ADMIN'] },
  {
    index: 'tools',
    label: '工具',
    icon: Tools,
    roles: ['ADMIN'],
    children: [
      { index: '/admin/picture', label: '在线图片链接' },
      { index: '/admin/agnes-video', label: 'Agnes 视频生成' },
      { index: '/admin/agnes-image', label: 'Agnes 图片生成' }
    ]
  },
  { index: '/admin/configs', label: '系统配置', icon: Setting, roles: ['ADMIN'] },
  { index: '/admin/ai-model', label: 'AI 对话配置', icon: Platform, roles: ['ADMIN'] },
  { index: '/admin/memory', label: '记忆管理', icon: Memo, roles: ['ADMIN'] },
  { index: '/admin/ideas', label: '念生 · 想法', icon: MagicStick, roles: ['ADMIN'] }
]

const visibleMenus = computed(() => {
  const role = authStore.role || 'READER'
  return MENUS.filter((item) => item.roles.includes(role))
})

// 侧边栏高亮菜单计算
const activeMenu = computed(() => route.path)

// 顶栏标题：优先路由 meta.title，其次按菜单名兜底
const currentTitle = computed(() => {
  if (route.meta?.title) return route.meta.title
  const hit = MENUS.find((m) => m.index === route.path)
  if (hit) return hit.label
  const child = MENUS.flatMap((m) => m.children || []).find((c) => c.index === route.path)
  return child?.label || ''
})

const roleLabel = computed(() => {
  const map = { ADMIN: '管理员', AUTHOR: '作者', READER: '读者' }
  return map[authStore.role] || authStore.role
})

const avatarText = computed(() => {
  const name = authStore.displayName || authStore.username || ''
  return name ? name.slice(0, 1).toUpperCase() : '?'
})

// 下拉菜单操作
const handleCommand = (command) => {
  if (command === 'logout') {
    handleLogout()
  } else if (command === 'profile') {
    router.push({ name: 'AdminProfile' })
  }
}

// 登出逻辑
const handleLogout = () => {
  ElMessageBox.confirm('确定要退出当前账号并返回登录页吗？', '安全登出提示', {
    confirmButtonText: '确定',
    cancelButtonText: '取消',
    type: 'warning'
  })
    .then(() => {
      authStore.logout()
      ElMessage.success('登出成功')
      router.push('/login')
    })
    .catch(() => {})
}
</script>

<style lang="scss" scoped>
.admin-layout {
  height: 100vh;
  width: 100%;
  overflow: hidden;
  background: var(--bg);
}

.layout-aside {
  display: flex;
  flex-direction: column;
  background: var(--bg-elevated);
  border-right: 1px solid var(--border);
  transition: width 0.25s var(--ease-out);
  overflow: hidden;
}

.sidebar-logo {
  display: flex;
  flex-direction: column;
  justify-content: center;
  height: 60px;
  padding: 0 20px;
  border-bottom: 1px solid var(--border-subtle);
  flex-shrink: 0;
}

.is-narrow .sidebar-logo {
  align-items: center;
  padding: 0;
}

.sidebar-logo__name {
  font-family: var(--font-display);
  font-size: 1.25rem;
  font-weight: 600;
  letter-spacing: -0.02em;
  line-height: 1.2;
  color: var(--text-primary);
}

.sidebar-logo__sub {
  margin-top: 2px;
  font-family: var(--font-ui);
  font-size: 11px;
  letter-spacing: 0.12em;
  color: var(--text-muted);
}

.sidebar-menu {
  flex: 1;
  overflow-y: auto;
  overflow-x: hidden;
  border-right: none;
  padding: 8px 0;
  --el-menu-bg-color: transparent;
  --el-menu-text-color: var(--text-secondary);
  --el-menu-active-color: var(--accent-strong);
  --el-menu-hover-bg-color: var(--surface);
  --el-menu-item-height: 44px;
  --el-menu-sub-item-height: 40px;
  --el-menu-item-font-size: 14px;
  --el-menu-base-level-padding: 20px;
}

.sidebar-menu :deep(.el-menu-item),
.sidebar-menu :deep(.el-sub-menu__title) {
  margin: 2px 10px;
  border-radius: 4px;
  font-family: var(--font-ui);
}

.is-narrow .sidebar-menu :deep(.el-menu-item),
.is-narrow .sidebar-menu :deep(.el-sub-menu__title) {
  margin: 2px 6px;
  padding: 0 !important;
  justify-content: center;
}

.sidebar-menu :deep(.el-menu-item.is-active) {
  background: var(--accent-soft);
  font-weight: 600;
  box-shadow: inset 2px 0 0 var(--accent);
}

.main-container {
  display: flex;
  flex-direction: column;
  height: 100%;
  min-width: 0;
}

.layout-header {
  height: 60px;
  background: rgba(255, 253, 248, 0.86);
  backdrop-filter: blur(10px);
  border-bottom: 1px solid var(--border);
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 16px;
  padding: 0 24px;
}

.header-title {
  font-family: var(--font-display);
  font-size: 1.2rem;
  font-weight: 500;
  letter-spacing: -0.01em;
  color: var(--text-primary);
}

.header-right {
  display: flex;
  align-items: center;
  gap: 18px;
  min-width: 0;
}

.header-front-link {
  font-family: var(--font-ui);
  font-size: 13px;
  font-weight: 500;
  color: var(--text-secondary);
  white-space: nowrap;
  transition: color 0.2s;
}

.header-front-link:hover {
  color: var(--accent-strong);
}

.user-dropdown-link {
  cursor: pointer;
  display: flex;
  align-items: center;
  gap: 8px;
  font-family: var(--font-ui);
  font-size: 14px;
  color: var(--text-primary);
  outline: none;
}

.header-avatar {
  background-color: var(--accent-strong);
  color: #fbf8f1;
  font-size: 12px;
}

.header-nickname {
  max-width: 140px;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.header-role {
  padding: 2px 8px;
  font-size: 11px;
  font-weight: 600;
  color: var(--accent-strong);
  background: var(--accent-soft);
  border-radius: 2px;
}

.header-arrow {
  color: var(--text-muted);
}

.layout-main {
  background: var(--bg);
  padding: 22px;
  overflow-y: auto;
  flex: 1;
}

@media (max-width: 640px) {
  .layout-header {
    padding: 0 14px;
  }

  .layout-main {
    padding: 14px;
  }

  .header-front-link {
    display: none;
  }
}
</style>
