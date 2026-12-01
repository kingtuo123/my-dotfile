#!/bin/bash

dsh_home="${HOME}/Incus/dsh"
ssh_key="${HOME}/.ssh/dsh/dsh_ed25519"

function close() {
    ssh_pid=$(ss -nltp | grep '127.0.0.1:3080' | grep -Po '(?<=pid=)[0-9]+')
    if [[ -n "${ssh_pid}" ]]; then
        echo "关闭 ssh 转发..."
        kill -9 ${ssh_pid}
    fi
    echo "退出..."
    exit 0
}

trap close SIGINT
trap close SIGTERM

function get_ip() {
    dsh_ip=$(incus list dsh -c 4 -f csv,noheader | grep -Po '([0-9]{1,3}\.){3}[0-9]{1,3}' | tail -n1)
    if [[ -n "${dsh_ip}" ]];then
        return 0
    else
        return 1
    fi
}

function get_url() {
    url=$(incus exec dsh -- dsh-web url)
    if [[ -n "${url}" ]]; then
        return 0
    else
        return 1
    fi
}

function key_check() {
    local ret=0
    if [[ ! -e "${ssh_key}" || ! -e "${ssh_key}.pub" ]]; then
        echo "创建密钥..."
        rm -f ${ssh_key} ${ssh_key}.pub
        mkdir -p $(dirname ${ssh_key})
        ssh-keygen -N "" -t ed25519 -f ${ssh_key}
        ret=1
    fi
    if ! grep -q -o -F "$(<${ssh_key}.pub)" ${dsh_home}/.ssh/authorized_keys; then
        echo "容器授权..."
        mkdir -p ${dsh_home}/.ssh
        cat ${ssh_key}.pub >> ${dsh_home}/.ssh/authorized_keys
        ret=1
    fi
    return ${ret}
}

while true; do
    until get_ip; do
        echo "等待容器启动..."
        sleep 5
    done
    until get_url; do
        echo "等待获取地址..."
        sleep 5
    done
    until key_check; do
        echo "等待检查密钥..."
        sleep 0
    done
    echo "开启 ssh 转发..."
    echo "${url}"
    ssh -N -o StrictHostKeyChecking=accept-new -i ${ssh_key} -L 127.0.0.1:3080:127.0.0.1:3080 arch@${dsh_ip}
    sleep 5
done
