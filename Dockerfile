FROM tabulario/spark-iceberg:latest

ENV HADOOP_VERSION=3.3.1
ENV AWS_BUNDLE_VERSION=1.11.901


ADD https://repo1.maven.org/maven2/org/apache/hadoop/hadoop-aws/${HADOOP_VERSION}/hadoop-aws-${HADOOP_VERSION}.jar /opt/spark/jars/
ADD https://repo1.maven.org/maven2/com/amazonaws/aws-java-sdk-bundle/${AWS_BUNDLE_VERSION}/aws-java-sdk-bundle-${AWS_BUNDLE_VERSION}.jar /opt/spark/jars/
