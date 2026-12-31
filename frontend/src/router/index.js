import { createRouter, createWebHistory } from 'vue-router'

const SITE_NAME = '蒜泡水'

const routes = [
  {
    path: '/',
    component: () => import('@/layouts/SiteLayout.vue'),
    children: [
      {
        path: '',
        name: 'Home',
        component: () => import('@/views/home/index.vue'),
        meta: { title: '' }
      },
      {
        path: 'blog',
        name: 'Blog',
        component: () => import('@/views/blog/index.vue'),
        meta: { title: '文章' }
      },
      {
        path: 'article/:id',
        name: 'ArticleBrowse',
        component: () => import('@/views/article/index.vue'),
        meta: { title: '文章' }
      },
      {
        path: 'workbench',
        name: 'Workbench',
        component: () => import('@/views/workbench/index.vue'),
        meta: { title: '工作台' }
      },
      {
        path: 'life',
        name: 'Life',
        component: () => import('@/views/life/index.vue'),
        meta: { title: '拾光碎念' }
      },
      {
        path: 'resume',
        name: 'Resume',
        component: () => import('@/views/resume/index.vue'),
        meta: { title: '简历' }
      }
    ]
  },
  // 旧版 /home 标签页入口：保留兼容，映射到新路由
  {
    path: '/home',
    redirect: (to) => {
      const tabMap = { one: '/', two: '/blog', three: '/workbench', four: '/resume' }
      const tab = typeof to.query.tab === 'string' ? to.query.tab : ''
      const path = tabMap[tab] || '/'
      const query = { ...to.query }
      delete query.tab
      return { path, query }
    }
  },
  {
    path: '/login',
    name: 'Login',
    component: () => import('@/views/login/index.vue'),
    meta: { title: '登录' }
  },
  {
    path: '/admin/write',
    name: 'WriteArticle',
    component: () => import('@/views/admin/articles/write.vue'),
    meta: { title: '撰写文章', requiresAuth: true }
  },
  {
    path: '/admin',
    name: 'AdminLayout',
    component: () => import('@/views/admin/Layout.vue'),
    redirect: '/admin/articles',
    children: [
      // meta.roles 与后端 requireRoles / @PreAuthorize 一一对应：
      // ADMIN 全量，AUTHOR 仅文章/分类/标签（自己的内容），READER 不进后台
      {
        path: 'profile',
        name: 'AdminProfile',
        component: () => import('@/views/admin/Profile.vue'),
        meta: { title: '个人中心', roles: ['ADMIN', 'AUTHOR'] }
      },
      {
        path: 'users',
        name: 'AdminUsers',
        component: () => import('@/views/admin/users/index.vue'),
        meta: { title: '用户管理', roles: ['ADMIN'] }
      },
      {
        path: 'articles',
        name: 'AdminArticles',
        component: () => import('@/views/admin/articles/index.vue'),
        meta: { title: '文章管理', roles: ['ADMIN', 'AUTHOR'] }
      },
      {
        path: 'categories',
        name: 'AdminCategories',
        component: () => import('@/views/admin/categories/index.vue'),
        meta: { title: '分类管理', roles: ['ADMIN', 'AUTHOR'] }
      },
      {
        path: 'tags',
        name: 'AdminTags',
        component: () => import('@/views/admin/tags/index.vue'),
        meta: { title: '标签管理', roles: ['ADMIN', 'AUTHOR'] }
      },
      {
        path: 'comments',
        name: 'AdminComments',
        component: () => import('@/views/admin/comments/index.vue'),
        meta: { title: '评论管理', roles: ['ADMIN'] }
      },
      {
        path: 'links',
        name: 'AdminLinks',
        component: () => import('@/views/admin/links/index.vue'),
        meta: { title: '友链管理', roles: ['ADMIN'] }
      },
      {
        path: 'picture',
        name: 'picture',
        component: () => import('@/views/admin/tools/picture.vue'),
        meta: { title: '在线图片链接', roles: ['ADMIN'] }
      },
      {
        path: 'agnes-video',
        name: 'AgnesVideo',
        component: () => import('@/views/admin/tools/agnesVideo.vue'),
        meta: { title: 'Agnes 视频生成', roles: ['ADMIN'] }
      },
      {
        path: 'agnes-image',
        name: 'AgnesImage',
        component: () => import('@/views/admin/tools/agnesImage.vue'),
        meta: { title: 'Agnes 图片生成', roles: ['ADMIN'] }
      },
      {
        path: 'configs',
        name: 'AdminConfigs',
        component: () => import('@/views/admin/configs/index.vue'),
        meta: { title: '站点配置', roles: ['ADMIN'] }
      },
      {
        path: 'ai',
        name: 'AdminAiCenter',
        component: () => import('@/views/admin/ai/index.vue'),
        meta: { title: 'AI 中心', roles: ['ADMIN'] }
      },
      {
        path: 'ai-model',
        redirect: { path: '/admin/ai', query: { tab: 'providers' } }
      },
      {
        path: 'ai-agent',
        redirect: { path: '/admin/ai', query: { tab: 'capabilities' } }
      },
      {
        path: 'workbench',
        name: 'AdminWorkbench',
        component: () => import('@/views/admin/workbench/index.vue'),
        meta: { title: '工作台管理', roles: ['ADMIN'] }
      },
      {
        path: 'memory',
        name: 'AdminMemory',
        component: () => import('@/views/admin/memory/index.vue'),
        meta: { title: '记忆管理', roles: ['ADMIN'] }
      },
      {
        path: 'ideas',
        name: 'AdminIdeas',
        component: () => import('@/views/admin/ideas/index.vue'),
        meta: { title: '念生 · 想法', roles: ['ADMIN'] }
      }
    ]
  },
  { path: '/:pathMatch(.*)*', redirect: '/' }
]

const router = createRouter({
  history: createWebHistory(),
  routes,
  scrollBehavior(to, from, savedPosition) {
    if (savedPosition) return savedPosition
    if (to.hash) return { el: to.hash, behavior: 'smooth' }
    return { top: 0 }
  }
})

router.beforeEach((to) => {
  const token = localStorage.getItem('token')
  const role = localStorage.getItem('role')

  // 未登录访问需要权限的页面
  if (to.path.startsWith('/admin') && !token) {
    return {
      path: '/login',
      query: { redirect: to.fullPath }
    }
  }

  if (to.path.startsWith('/admin') && token) {
    // 后台只对 ADMIN / AUTHOR 开放（READER 一律回前台）
    if (role !== 'ADMIN' && role !== 'AUTHOR') {
      return '/'
    }
    // 页面级角色校验：AUTHOR 只能进文章/分类/标签，直接敲 URL 也进不去
    const allowed = to.meta?.roles
    if (Array.isArray(allowed) && !allowed.includes(role)) {
      return '/admin/articles'
    }
  }

  // 已登录访问登录/注册页 → 跳转
  if (to.path === '/login' && token) {
    return role === 'ADMIN' || role === 'AUTHOR' ? '/admin' : '/'
  }

  return true
})

router.afterEach((to) => {
  const title = to.meta?.title
  document.title = title ? `${title} · ${SITE_NAME}` : SITE_NAME
})

export default router
