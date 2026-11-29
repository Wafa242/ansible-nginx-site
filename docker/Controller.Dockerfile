FROM python:3.13-slim

RUN apt-get update \
    && apt-get install -y --no-install-recommends curl nano openssh-client \
    && rm -rf /var/lib/apt/lists/* \
    && pip install --no-cache-dir ansible-core

COPY docker/controller-entrypoint.sh /usr/local/bin/controller-entrypoint
RUN chmod 0755 /usr/local/bin/controller-entrypoint

COPY ansible /workspace/ansible
COPY site /workspace/site

ENV ANSIBLE_CONFIG=/workspace/ansible/ansible.cfg
ENV EDITOR=nano
WORKDIR /workspace
ENTRYPOINT ["/usr/local/bin/controller-entrypoint"]
