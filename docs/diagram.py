from diagrams import Diagram, Cluster, Edge
from diagrams.azure.storage import DataLakeStorage
from diagrams.azure.analytics import SynapseAnalytics
from diagrams.azure.identity import ManagedIdentities

graph_attrs = {"fontsize": "13", "bgcolor": "white", "pad": "0.5", "splines": "ortho"}
node_attrs = {"fontsize": "11"}

with Diagram(
    "Medallion Lakehouse on ADLS Gen2 and Synapse Serverless",
    filename="docs/architecture",
    show=False,
    direction="LR",
    graph_attr=graph_attrs,
    node_attr=node_attrs,
):
    with Cluster("ADLS Gen2 (hierarchical namespace)"):
        bronze = DataLakeStorage("bronze\n(CSV)")
        silver = DataLakeStorage("silver\n(Parquet)")
        gold = DataLakeStorage("gold\n(Parquet)")

    synapse = SynapseAnalytics("Synapse\nserverless SQL")
    mi = ManagedIdentities("workspace\nmanaged identity")

    mi >> Edge(style="dashed", label="Blob Data Contributor") >> synapse
    bronze >> Edge(label="OPENROWSET") >> synapse
    synapse >> Edge(label="CETAS") >> silver
    silver >> Edge(label="CETAS") >> synapse
    synapse >> Edge(label="CETAS") >> gold
    gold >> Edge(label="query") >> synapse
