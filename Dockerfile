FROM debian:trixie

LABEL "maintainer"="Hendrik Kleinwächter <hendrik.kleinwaechter@gmail.com>"
LABEL "repository"="https://github.com/hendricius/the-sourdough-framework"
LABEL "homepage"="https://github.com/hendricius/the-sourdough-framework"
LABEL org.opencontainers.image.source="https://github.com/hendricius/the-sourdough-framework"

# Print release information if needed
RUN cat /etc/*release*

# Install base dependencies
RUN apt-get update && \
    apt-get install --yes -y --no-install-recommends \
    sudo \
    make \
    tidy \
    pandoc \
    zip \
    git \
    wget \
    ruby3.3 \
    ruby-dev \
    imagemagick \
    # rsvg-convert: the Kindle ebook gets its SVG pictures as PNG
    librsvg2-bin \
    rsync \
    wget \
    perl \
    xzdec \
    # dvisvgm dependencies
    build-essential \
    fonts-texgyre \
    fontconfig \
    libfontconfig1 \
    libkpathsea-dev \
    libptexenc-dev \
    libsynctex-dev \
    libx11-dev \
    libxmu-dev \
    libxaw7-dev \
    libxt-dev \
    libxft-dev \
    libwoff-dev

# Install TeX
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
    texlive-full \
    texlive-luatex

# Compile latest dvisvgm
RUN wget https://github.com/mgieseki/dvisvgm/releases/download/3.1.2/dvisvgm-3.1.2.tar.gz && \
    mv dvisvgm-3.1.2.tar.gz dvisvgm.tar.gz && \
    tar -xzf dvisvgm.tar.gz && \
    cd dvisvgm-* && \
    ./configure && \
    make && \
    make install

# make4ht stays at this commit. Since 23.11.2026 it reads the book with
# \input{book.tex}, and tex4ht then loads book.4ht (made for the book class)
# on top of scrbook.4ht: the first \chapter ends in "TeX capacity exceeded".
RUN git clone https://github.com/michal-h21/make4ht.git && \
  cd make4ht && \
  git checkout f3aeb32fc66127d5d75859e9ca9b055a2836c2ad && \
  make && \
  make install

# Make sure everything is UTF-8
RUN echo "export LC_ALL=en_US.UTF-8" >> /root/.bashrc && \
    echo "export LANG=en_US.UTF-8" >> /root/.bashrc

WORKDIR /root

# Install ruby for the website build process
RUN gem install bundler
COPY website/Gemfile.lock /root
COPY website/Gemfile /root
COPY website/.ruby-version /root
RUN bundle install

CMD ["/bin/bash"]
