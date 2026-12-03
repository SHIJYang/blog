<template>
  <el-container class="admin-layout-container">
    <!-- 侧边栏导航 -->
    <el-aside width="200px" class="layout-aside">
      <div class="sidebar-logo">
        <span>博客管理系统</span>
      </div>

      <el-menu :default-active="activeMenu" class="sidebar-menu" router>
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
            <span>{{ item.label }}</span>
          </el-menu-item>
        </template>
      </el-menu>
    </el-aside>

    <el-container class="main-container">
      <!-- 顶栏：当前页 + 当前账号 -->
      <el-header class="layout-header" height="60px">
        <div class="header-left">{{ currentTitle }}</div>

        <el-dropdown trigger="click" @command="handleCommand">
          <span class="user-dropdown-link">
            <el-avatar :size="28" :src="authStore.userInfo?.avatar || undefined" class="header-avatar">
              {{ avatarText }}
            </el-avatar>
            <span class="header-nickname">{{ authStore.displayName || '未登录' }}</span>
            <el-tag v-if="authStore.role" size="small" :type="roleTagType" class="header-role">
              {{ roleLabel }}
            </el-tag>
            <el-icon class="header-arrow"><ArrowDown /></el-icon>
          </span>
          <template #dropdown>
            <el-dropdown-menu>
              <el-dropdown-item command="profile">个人中心</el-dropdown-item>
              <el-dropdown-item command="logout" divided>退出登录</el-dropdown-item>
            </el-dropdown-menu>
          </template>
        </el-dropdown>
      </el-header>

      <!-- 主要内容渲染区 -->
      <el-main class="layout-main">
        <router-view />
      </el-main>
    </el-container>
  </el-container>
</template>

<script setup>
import { computed, onMounted } from 'vue'
import { useRouter, useRoute } from 'vue-router'
import { ElMessageBox, ElMessage } from 'element-plus'
import { useAuthStore } from '@/stores/auth'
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

const roleTagType = computed(() => {
  const map = { ADMIN: 'danger', AUTHOR: 'warning', READER: 'info' }
  return map[authStore.role] || 'info'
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

onMounted(() => {
  // 刷新页面后 store 是空的，补拉一次当前用户（失败不阻塞，401 由拦截器统一处理）
  if (authStore.token && !authStore.userInfo) {
    authStore.fetchMe().catch(() => {})
  }
})
</script>

<style lang="scss" scoped>
.admin-layout-container {
  height: 100vh;
  width: 100vw;
  overflow: hidden;

  .layout-aside {
    display: flex;
    flex-direction: column;

    .sidebar-logo {
      height: 60px;
      line-height: 60px;
      text-align: center;
      font-size: 1.125rem;
      font-weight: bold;
    }

    .sidebar-menu {
      border-right: none;
      flex: 1;
      overflow-y: auto;
    }
  }

  .main-container {
    display: flex;
    flex-direction: column;
    height: 100%;
    min-width: 0;
  }

  .layout-header {
    height: 60px;
    background-color: #fff;
    border-bottom: 1px solid var(--el-border-color-light);
    display: flex;
    justify-content: space-between;
    align-items: center;
    padding: 0 20px;

    .header-left {
      font-size: 0.875rem;
      color: var(--el-text-color-secondary);
    }

    .user-dropdown-link {
      cursor: pointer;
      display: flex;
      align-items: center;
      gap: 8px;
      font-size: 0.938rem;
      color: var(--el-text-color-primary);
      outline: none;
    }

    .header-avatar {
      background-color: var(--el-color-primary);
      color: #fff;
      font-size: 0.8rem;
    }

    .header-nickname {
      max-width: 160px;
      overflow: hidden;
      text-overflow: ellipsis;
      white-space: nowrap;
    }

    .header-role {
      transform: scale(0.9);
    }

    .header-arrow {
      color: var(--el-text-color-secondary);
    }
  }

  .layout-main {
    background-color: var(--el-fill-color-blank);
    padding: 20px;
    overflow-y: auto;
    flex: 1;
  }
}
</style>
