FROM kasmweb/core-ubuntu-resolute:develop-rolling

USER root

ENV DEBIAN_FRONTEND=noninteractive
ENV LANG=en_US.UTF-8
ENV LC_ALL=en_US.UTF-8

# 1. Install base tools, locales, and repository prerequisites
RUN apt-get update && apt-get install -y --no-install-recommends \
    curl \
    git \
    nano \
    gnupg \
    lsb-release \
    locales \
    software-properties-common \
    mesa-utils \
    libgl1-mesa-dri \
    && locale-gen en_US en_US.UTF-8 \
    && update-locale LC_ALL=en_US.UTF-8 LANG=en_US.UTF-8 \
    && add-apt-repository universe -y \
    && rm -rf /var/lib/apt/lists/*

# 2. Add the official ROS 2 apt repository
RUN ROS_APT_SOURCE_VERSION=$(curl -fsSL -o /dev/null -w '%{url_effective}' https://github.com/ros-infrastructure/ros-apt-source/releases/latest | awk -F/ '{print $NF}') \
    && curl -fsSL -o /tmp/ros2-apt-source.deb "https://github.com/ros-infrastructure/ros-apt-source/releases/download/${ROS_APT_SOURCE_VERSION}/ros2-apt-source_${ROS_APT_SOURCE_VERSION}.$(. /etc/os-release && echo ${UBUNTU_CODENAME:-${VERSION_CODENAME}})_all.deb" \
    && dpkg -i /tmp/ros2-apt-source.deb \
    && rm -f /tmp/ros2-apt-source.deb \
    && rm -rf /var/lib/apt/lists/*

# 3. Add the official OSRF Gazebo apt repository for Gazebo Jetty
RUN curl -fsSL https://packages.osrfoundation.org/gazebo.gpg -o /usr/share/keyrings/pkgs-osrf-archive-keyring.gpg \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/pkgs-osrf-archive-keyring.gpg] https://packages.osrfoundation.org/gazebo/ubuntu-stable $(. /etc/os-release && echo ${UBUNTU_CODENAME:-${VERSION_CODENAME}}) main" | tee /etc/apt/sources.list.d/gazebo-stable.list > /dev/null

# 4. Install ROS 2 Lyrical, Gazebo Jetty, ros_gz integration, and dev/test tools
RUN apt-get update \
    && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
        ros-lyrical-desktop \
        ros-lyrical-ros-gz \
        gz-jetty \
        ros-dev-tools \
        python3-mypy \
        python3-pip \
        python3-pytest \
        python3-pytest-cov \
        python3-pytest-mock \
        python3-pytest-repeat \
        python3-pytest-rerunfailures \
        python3-pytest-runner \
        python3-pytest-timeout \
    && rm -rf /var/lib/apt/lists/*

# 5. Initialize rosdep (safe if already initialized) and configure colcon mixins
RUN ([ -f /etc/ros/rosdep/sources.list.d/20-default.list ] || rosdep init) \
    && rosdep update \
    && colcon mixin add default https://github.com/colcon/colcon-mixin-repository/raw/master/index.yaml \
    && colcon mixin update default

# 6. Auto-source ROS 2 Lyrical, optional user workspace, and software OpenGL
RUN echo "if [ -f /opt/ros/lyrical/setup.bash ]; then source /opt/ros/lyrical/setup.bash; fi" >> /etc/bash.bashrc \
    && echo "if [ -f /home/kasm-user/ros2_ws/install/setup.bash ]; then source /home/kasm-user/ros2_ws/install/setup.bash; fi" >> /etc/bash.bashrc \
    && echo "export LIBGL_ALWAYS_SOFTWARE=1" >> /etc/bash.bashrc

# Fix ownership of dotfiles created as root before switching to USER 1000
RUN chown -R 1000:1000 /home/kasm-user/.ros /home/kasm-user/.colcon

# Switch back to the default Kasm desktop user
USER 1000
WORKDIR /home/kasm-user

# Update rosdep cache for the non-root user
RUN rosdep update