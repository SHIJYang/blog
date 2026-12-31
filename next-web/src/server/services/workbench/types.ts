export type WorkbenchAsset = {
  id: number
  name: string
  size: number
  contentType: string
  downloadUrl: string
}

export type WorkbenchRepoMeta = {
  fullName?: string
  htmlUrl?: string
  avatarUrl?: string
  stars?: number
  forks?: number
  language?: string | null
  license?: string | null
  defaultBranch?: string
  archived?: boolean
  pushedAt?: string | null
}

export type WorkbenchRelease = {
  tag: string
  name: string
  publishedAt: string | null
  url: string | null
  assets: WorkbenchAsset[]
}

export type GithubPreview = {
  repo: string
  fullName: string
  name: string
  description: string
  meta: WorkbenchRepoMeta
  release: WorkbenchRelease | null
  branches: string[]
  fetchedAt: string
}

export type WorkbenchProjectInput = {
  id?: number | null
  repo: string
  name: string
  description?: string | null
  category?: string | null
  tags?: string[]
  branch?: string
  includeSource?: number | boolean
  assetMode?: 'all' | 'selected'
  assets?: WorkbenchAsset[]
  featured?: number | boolean
  sort?: number
  status?: number | boolean
  releaseTag?: string | null
  releaseName?: string | null
  releasePublishedAt?: string | null
  releaseUrl?: string | null
  repoMeta?: WorkbenchRepoMeta
}
