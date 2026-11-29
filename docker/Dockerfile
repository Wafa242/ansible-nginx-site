FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update \
    && apt-get install -y --no-install-recommends openssh-server python3 sudo \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --create-home --shell /bin/bash deploy \
    && printf 'deploy ALL=(ALL) NOPASSWD:ALL\n' > /etc/sudoers.d/deploy \
    && chmod 0440 /etc/sudoers.d/deploy \
    && mkdir -p /run/sshd

COPY target-entrypoint.sh /usr/local/bin/target-entrypoint
RUN chmod 0755 /usr/local/bin/target-entrypoint

EXPOSE 22 80
ENTRYPOINT ["/usr/local/bin/target-entrypoint"]
