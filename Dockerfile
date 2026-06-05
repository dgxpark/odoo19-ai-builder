FROM ubuntu:noble
SHELL ["/bin/bash", "-xo", "pipefail", "-c"]
ENV LANG=en_US.UTF-8

# 1. 安裝 Linux 基礎工具、依賴與 Git
RUN apt-get update && \
    DEBIAN_FRONTEND=noninteractive \
    apt-get install -y --no-install-recommends \
        ca-certificates curl dirmngr fonts-noto-cjk gnupg libssl-dev git \
        node-less npm python3-magic python3-num2words python3-odf \
        python3-pdfminer python3-pip python3-phonenumbers python3-pyldap \
        python3-qrcode python3-renderpm python3-setuptools python3-slugify \
        python3-vobject python3-watchdog python3-xlrd python3-xlwt xz-utils \
        python3-paramiko python3-dbfread python3-google-auth python3-jwt \
        python3-xmlsec python3-zeep python3-dev libxmlsec1-dev pkg-config && \
    rm -rf /var/lib/apt/lists/*

# 2. 安裝 PostgreSQL 客户端與 Web 打印組件
RUN echo "deb http://apt.postgresql.org/pub/repos/apt/ noble-pgdg main" > /etc/apt/sources.list.d/pgdg.list && \
    curl -sSL https://www.postgresql.org/media/keys/ACCC4CF8.asc | apt-key add - && \
    apt-get update && apt-get install --no-install-recommends -y postgresql-client && \
    rm -rf /var/lib/apt/lists/*

RUN npm install -g rtlcss

# 3. 偵測並下載 Odoo 19 最新核心
ENV ODOO_VERSION=19.0
RUN LATEST=$(curl -s "http://nightly.odoo.com/19.0/nightly/deb/" | grep -oE "odoo_19\.0\.[0-9]{8}" | cut -d. -f3 | sort -u | tail -1) && \
    DEB_URL="http://nightly.odoo.com/19.0/nightly/deb/odoo_19.0.${LATEST}_all.deb" && \
    curl --retry 5 --retry-connrefused --retry-delay 3 -o odoo.deb -sSL $DEB_URL && \
    apt-get update && apt-get -y install --no-install-recommends ./odoo.deb && \
    rm -rf /var/lib/apt/lists/* odoo.deb

# 4. 🔥 終極修復：解除 Ubuntu PEP 668 限制，強行灌入 LangChain 等所有 AI 依賴套件
RUN rm -f /usr/lib/python3.*/EXTERNALLY-MANAGED && \
    pip3 install --no-cache-dir pdf417gen langchain langchain-community langchain-openai chromadb pypdf openpyxl

# 5. 生成配置文件
RUN mkdir -p /etc/odoo && \
    echo -e "[options]\naddon_path = /usr/lib/python3/dist-packages/odoo/addons,/mnt/enterprise-addons,/mnt/extra-addons\ndata_dir = /var/lib/odoo" > /etc/odoo/odoo.conf && \
    chown odoo /etc/odoo/odoo.conf && \
    mkdir -p /mnt/extra-addons && \
    chown -R odoo /mnt/extra-addons

# 6. 不動朋友的倉庫，直接把他的代碼 Clone 到容器的企業版路徑
RUN git clone -b ci-manager https://github.com/mosssprint/odoo-enterprise-mirror.git /mnt/enterprise-addons && \
    chown -R odoo:odoo /mnt/enterprise-addons

VOLUME ["/var/lib/odoo", "/mnt/extra-addons"]
EXPOSE 8069 8071 8072
ENV ODOO_RC=/etc/odoo/odoo.conf
USER odoo

CMD ["odoo"]
