resource "aws_s3_bucket" "status_web" {
  bucket        = var.web_bucket_name
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "status_web" {
  bucket = aws_s3_bucket.status_web.id

  block_public_acls       = false
  block_public_policy     = false
  ignore_public_acls      = false
  restrict_public_buckets = false
}

resource "aws_s3_bucket_website_configuration" "status_web" {
  bucket = aws_s3_bucket.status_web.id

  index_document {
    suffix = "index.html"
  }
}

resource "aws_s3_bucket_policy" "status_web_public_read" {
  bucket = aws_s3_bucket.status_web.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = "*"
        Action    = "s3:GetObject"
        Resource  = "${aws_s3_bucket.status_web.arn}/*"
      }
    ]
  })

  depends_on = [aws_s3_bucket_public_access_block.status_web]
}

resource "aws_s3_object" "web_index" {
  bucket       = aws_s3_bucket.status_web.id
  key          = "index.html"
  source       = "${path.module}/../../web/index.html"
  etag         = filemd5("${path.module}/../../web/index.html")
  content_type = "text/html; charset=utf-8"
}

resource "aws_s3_object" "web_style" {
  bucket       = aws_s3_bucket.status_web.id
  key          = "style.css"
  source       = "${path.module}/../../web/style.css"
  etag         = filemd5("${path.module}/../../web/style.css")
  content_type = "text/css; charset=utf-8"
}

resource "aws_s3_object" "web_app" {
  bucket = aws_s3_bucket.status_web.id
  key    = "app.js"
  content = replace(
    file("${path.module}/../../web/app.js"),
    "/const API_BASE_URL = \"[^\"]*\";/",
    "const API_BASE_URL = \"${aws_api_gateway_stage.prod.invoke_url}\";"
  )
  content_type = "application/javascript; charset=utf-8"
}
