FROM maven:3.9.9-eclipse-temurin-23 AS build
WORKDIR /workspace
COPY . .
RUN --mount=type=cache,target=/root/.m2 mvn -pl bot,scrapper -am package -DskipTests

FROM build AS test
RUN --mount=type=cache,target=/root/.m2 mvn -pl bot,scrapper -am test '-Dtest=**/unit/*Test' -Dsurefire.failIfNoSpecifiedTests=false

FROM eclipse-temurin:23-jre
RUN apt-get update && apt-get install -y --no-install-recommends curl && rm -rf /var/lib/apt/lists/*
WORKDIR /app
ARG MODULE=scrapper
COPY --from=build /workspace/${MODULE}/target/${MODULE}-1.0.jar /app/app.jar
USER 10001:10001
ENV JAVA_TOOL_OPTIONS="-XX:MaxRAMPercentage=70"
ENTRYPOINT ["java", "-jar", "/app/app.jar"]
