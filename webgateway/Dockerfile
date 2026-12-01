ARG IMAGE=containers.intersystems.com/intersystems/webgateway:latest-em
FROM $IMAGE

RUN apt-get update
RUN apt-get install -y build-essential cmake zlib1g-dev libcppunit-dev git subversion wget && rm -rf /var/lib/apt/lists/*

# Load SSL before ports.conf evaluates its conditional Listen 443 directive.
RUN a2enmod ssl headers
