export async function GET() {
  return Response.json({
    name: 'blog-next-api',
    status: 'ok',
    time: new Date().toISOString(),
  })
}
