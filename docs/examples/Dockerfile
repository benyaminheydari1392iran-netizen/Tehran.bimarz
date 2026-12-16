# ------------------------------------------------------------------
#  تهران بی‌مرز — سرور headless گودو برای Hugging Face Space (Docker SDK)
#  ⚠️ نوشته شده ولی روی Space واقعی build/اجرا نشده است.
#
#  کنار این فایل در ریشهٔ Space باید باشد:
#     Dockerfile
#     README.md   (frontmatter: sdk: docker , app_port: 7860)
#     server.pck  (export «Linux Server» با dedicated_server=true)
# ------------------------------------------------------------------
FROM debian:bookworm-slim

ARG GODOT_VERSION=4.3
ARG GODOT_RELEASE=stable

# فقط ابزار دانلود؛ باینری لینوکس گودو کتابخانه‌های گرافیکی را در حالت --headless لازم ندارد.
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates wget unzip libfontconfig1 \
 && rm -rf /var/lib/apt/lists/*

# باینری رسمی Godot 4.3 لینوکس x86_64 (در Godot 4 باینری headless جدا وجود ندارد؛ همین باینری با --headless اجرا می‌شود)
RUN wget -q "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-${GODOT_RELEASE}/Godot_v${GODOT_VERSION}-${GODOT_RELEASE}_linux.x86_64.zip" -O /tmp/godot.zip \
 && unzip -q /tmp/godot.zip -d /tmp \
 && mv "/tmp/Godot_v${GODOT_VERSION}-${GODOT_RELEASE}_linux.x86_64" /usr/local/bin/godot \
 && chmod +x /usr/local/bin/godot \
 && rm -f /tmp/godot.zip

# Hugging Face کانتینر را با UID 1000 اجرا می‌کند
RUN useradd -m -u 1000 user
USER user
ENV HOME=/home/user
WORKDIR /home/user/app

COPY --chown=user server.pck ./server.pck

EXPOSE 7860

# --server برای اطمینان (pck با dedicated_server خودش هم سرور را روشن می‌کند)
CMD ["godot", "--headless", "--main-pack", "server.pck", "--", "--server"]
