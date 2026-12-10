# Local-only file server for the V5 staging meshes (127.0.0.1, read-only, stage folder only).
$root = Join-Path $PSScriptRoot "..\..\export\Abdur\V5\_stage_json"
$l = New-Object System.Net.HttpListener; $l.Prefixes.Add("http://127.0.0.1:8765/"); $l.Start(); "listening"
while ($l.IsListening) {
  $c = $l.GetContext(); $rel = [Uri]::UnescapeDataString($c.Request.Url.AbsolutePath.TrimStart('/')) -replace '\.\.', ''
  $f = Join-Path $root $rel
  if ($rel -eq 'quit') { $c.Response.Close(); break }
  if (Test-Path $f -PathType Leaf) { $b = [IO.File]::ReadAllBytes($f); $c.Response.ContentType = "application/json"; $c.Response.OutputStream.Write($b, 0, $b.Length) } else { $c.Response.StatusCode = 404 }
  $c.Response.Close()
}
$l.Stop()
