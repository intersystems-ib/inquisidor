ARG IMAGE=containers.intersystems.com/intersystems/iris:latest-em
FROM $IMAGE AS automl-runtime

USER root

WORKDIR /opt/irisapp
RUN chown -R irisowner:irisowner /opt/irisapp


# AutoML is the native IntegratedML provider; application orchestration is ObjectScript.
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        python3 \
        python3-pip \
        libgomp1 \
        ca-certificates \
        unzip && \
    rm -rf /var/lib/apt/lists/*

ENV PIP_ROOT_USER_ACTION=ignore

ARG AUTOML_VERSION=1.0.3
RUN python3 -m pip install \
    --index-url https://registry.intersystems.com/pypi/simple \
    --no-cache-dir --target /usr/irissys/mgr/python \
    "intersystems-iris-automl${AUTOML_VERSION:+==${AUTOML_VERSION}}" && \
    chown -R irisowner:irisowner /usr/irissys/mgr/python

COPY requirements.txt /opt/irisapp/requirements.txt
RUN python3 -m pip install --break-system-packages --no-cache-dir -r /opt/irisapp/requirements.txt

COPY --chown=irisowner:irisowner /iris/automl-durable.sh /opt/irisapp/bin/automl-durable.sh
RUN chmod 755 /opt/irisapp/bin/automl-durable.sh

USER irisowner
CMD ["--after", "/opt/irisapp/bin/automl-durable.sh"]

FROM automl-runtime AS application
USER irisowner

COPY --chown=irisowner:irisowner /iris/src src

COPY --chown=$ISC_PACKAGE_MGRUSER:$ISC_PACKAGE_IRISGROUP /iris/certificates /certificates
RUN chmod +x /certificates

COPY --chown=$ISC_PACKAGE_MGRUSER:$ISC_PACKAGE_IRISGROUP /iris/irissession.sh /
RUN chmod +x /irissession.sh

COPY --chown=$ISC_PACKAGE_MGRUSER:$ISC_PACKAGE_IRISGROUP /iris/DemoSetup.Utilities.cls . 
RUN chmod +x /opt/irisapp/DemoSetup.Utilities.cls

COPY --chown=$ISC_PACKAGE_MGRUSER:$ISC_PACKAGE_IRISGROUP /iris/iris.cpf /
RUN chmod +x /iris.cpf

COPY --chown=$ISC_PACKAGE_MGRUSER:$ISC_PACKAGE_IRISGROUP /iris/ApplicationInquisidor.xml /
RUN chmod +x /ApplicationInquisidor.xml

COPY --chown=$ISC_PACKAGE_MGRUSER:$ISC_PACKAGE_IRISGROUP /iris/sql/init.sql /
RUN chmod +x /init.sql

ENV ISC_CPF_MERGE_FILE=/iris.cpf

COPY --chown=$ISC_PACKAGE_MGRUSER:$ISC_PACKAGE_IRISGROUP /iris/iris.key /usr/irissys/mgr
RUN chmod +x /usr/irissys/mgr/iris.key

COPY /iris/iris.script /tmp/iris.script

RUN iris start IRIS \
	&& iris session IRIS < /tmp/iris.script \
    && iris stop IRIS quietly
