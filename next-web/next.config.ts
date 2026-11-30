import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  /* config options here */
  cacheComponents: true,
  partialPrefetching: true,
  // sanitize-html 依赖 postcss，交给 Node 运行时按需 require，避免 Turbopack 打包外部模块报错
  serverExternalPackages: ["sanitize-html"],
};

export default nextConfig;
